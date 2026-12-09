import FerruPlatform
import Foundation
import SwiftUI

@MainActor
final class PerformanceController: ObservableObject {
    enum Phase { case idle, recording, stopped }
    @Published private(set) var phase = Phase.idle
    @Published private(set) var latest: PerformanceReading?
    @Published private(set) var current: LabSample?
    @Published private(set) var ownCurrent: PerformanceEngine.Point?
    @Published private(set) var live = [LabSample]()
    @Published private(set) var sessions = [PerformanceSession]()
    @Published private(set) var pending: PerformanceSession?
    @Published private(set) var issue: String?
    @Published private(set) var busy = false
    @Published private(set) var unreadable = 0
    @Published var interval = 2
    @Published private(set) var captured = 0
    @Published private(set) var elapsed = 0.0
    private var recordingInterval = 2

    private let provider = PerformanceProvider()
    private let archive = PerformanceArchive.local
    private var monitor: Task<Void, Never>?
    private var generation = 0
    private var visible = false
    private var archiveLoaded = false
    private var previousPlayer: PerformanceEngine.Raw?
    private var previousSelf: PerformanceEngine.Raw?
    private var startedAt: Date?
    private var recordedVersion = ""
    private var recording = [LabSample]()
    private var origin: UInt64?
    private var liveOrigin: UInt64?
    private var recordedPID: Int32?
    private var recordedStart: UInt64?
    private var missedPlayer = 0

    func setVisible(_ value: Bool) {
        visible = value
        reconcile()
        if value && !archiveLoaded { refreshArchive() }
    }

    func start() {
        guard phase != .recording, pending == nil, let player = latest?.player,
              let version = latest?.playerVersion else { return }
        issue = nil
        startedAt = Date()
        recordedVersion = version
        recordingInterval = interval
        captured = 0
        elapsed = 0
        missedPlayer = 0
        recordedPID = player.pid
        recordedStart = player.startUS
        origin = nil
        recording.removeAll(keepingCapacity: true)
        phase = .recording
        reconcile()
    }

    func stop() {
        guard phase == .recording, let date = startedAt else { return }
        phase = .idle
        if !recording.isEmpty {
            do {
                pending = try PerformanceSession(title: "", notes: "", date: date, version: recordedVersion,
                    intervalSeconds: recordingInterval, system: ProcessInfo.processInfo.operatingSystemVersionString, samples: recording)
                phase = .stopped
            } catch { issue = "summary" }
        } else { issue = "empty" }
        recording.removeAll()
        reconcile()
    }

    func discard() {
        pending = nil
        phase = .idle
    }

    func save(title: String, notes: String) {
        guard var session = pending else { return }
        session.title = String(title.prefix(80))
        session.notes = String(notes.prefix(400))
        perform {
            try await self.archive.save(session)
            self.discard()
            try await self.readArchive()
        }
    }

    func rename(_ session: PerformanceSession, title: String) {
        var copy = session
        copy.title = String(title.prefix(80))
        perform {
            try await self.archive.save(copy)
            try await self.readArchive()
        }
    }

    func delete(_ id: UUID) {
        perform {
            try await self.archive.delete(id)
            try await self.readArchive()
        }
    }

    func export(_ session: PerformanceSession, to url: URL, csv: Bool) {
        perform {
            try await Task.detached {
                let bytes = try csv ? Data(session.csv().utf8) : PerformanceArchive.exportJSON(session)
                try ConfigurationFiles.writePerformanceExport(bytes, to: url)
            }.value
        }
    }

    func refreshArchive() {
        perform {
            try await self.readArchive()
        }
    }

    private func readArchive() async throws {
        let history = try await archive.history()
        sessions = history.sessions
        unreadable = history.unreadable
        archiveLoaded = true
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        issue = nil
        Task {
            defer { busy = false }
            do { try await action() }
            catch PerformanceArchive.Failure.full { issue = "full" }
            catch ConfigurationFiles.Failure.existingFile { issue = "exists" }
            catch { issue = "store" }
        }
    }

    private func reconcile() {
        let needed = visible || phase == .recording
        if !needed {
            generation += 1
            monitor?.cancel()
            monitor = nil
            previousPlayer = nil
            previousSelf = nil
            latest = nil
            current = nil
            ownCurrent = nil
            live.removeAll()
            liveOrigin = nil
            let token = generation
            Task { if token == generation { await provider.stop() } }
            return
        }
        guard monitor == nil else { return }
        generation += 1
        let token = generation
        monitor = Task { [weak self, provider] in
            while !Task.isCancelled {
                let sample = await provider.sample()
                guard let self, self.generation == token, !Task.isCancelled else { return }
                self.ingest(sample)
                do {
                    try await Task.sleep(nanoseconds: UInt64(self.phase == .recording ? self.recordingInterval : max(self.interval, 1)) * 1_000_000_000)
                } catch { return }
            }
        }
    }

    private func ingest(_ reading: PerformanceReading) {
        latest = reading
        let time = reading.timestampNS
        let own = reading.ferrublox.map { raw($0, time: time) }
        let ownPoint = own.flatMap { try? PerformanceEngine.point(previous: previousSelf, current: $0) }
        previousSelf = own
        ownCurrent = ownPoint
        guard let process = reading.player else {
            previousPlayer = nil
            current = nil
            live.removeAll()
            liveOrigin = nil
            if phase == .recording {
                missedPlayer += 1
                if reading.playerState == "notRunning" || missedPlayer >= 3 {
                    stop()
                    issue = reading.playerState == "notRunning" ? "playerStopped" : "playerUnavailable"
                }
            }
            return
        }

        missedPlayer = 0
        let next = raw(process, time: time)
        if let previousPlayer, previousPlayer.pid != next.pid || previousPlayer.start_id != next.start_id {
            live.removeAll()
            liveOrigin = nil
        }
        guard let point = try? PerformanceEngine.point(previous: previousPlayer, current: next) else { return }
        previousPlayer = next
        let base = liveOrigin ?? time
        liveOrigin = base
        let sample = LabSample(player: point.relative(to: base), ferrublox: ownPoint?.relative(to: base),
                               thermal: reading.thermal, pressure: reading.pressure)
        current = sample
        live.append(sample)
        if live.count > 120 { live.removeFirst(live.count - 120) }

        guard phase == .recording else { return }
        guard recordedPID == process.pid, recordedStart == process.startUS else {
            stop()
            issue = "playerStopped"
            return
        }
        let first = origin ?? time
        origin = first
        // The initial probe has no interval belonging entirely to this recording.
        let playerPoint = recording.isEmpty ? withoutCPU(point) : point
        let appPoint = recording.isEmpty ? ownPoint.map(withoutCPU) : ownPoint
        recording.append(LabSample(player: playerPoint.relative(to: first),
                                   ferrublox: appPoint?.relative(to: first),
                                   thermal: reading.thermal, pressure: reading.pressure))
        captured = recording.count
        elapsed = Double(time - first) / 1e9
        if recording.count >= PerformanceSession.sampleLimit { stop(); issue = "limit" }
    }

    private func raw(_ reading: ProcessPerformanceReading, time: UInt64) -> PerformanceEngine.Raw {
        PerformanceEngine.Raw(pid: reading.pid, startID: reading.startUS, time: time,
                              cpu: reading.cpuTimeNS, rss: reading.residentBytes)
    }

    private func withoutCPU(_ source: PerformanceEngine.Point) -> PerformanceEngine.Point {
        PerformanceEngine.Point(time: source.monotonic_ns, cpu: nil, rss: source.rss_bytes, privateBytes: source.private_bytes)
    }
}
