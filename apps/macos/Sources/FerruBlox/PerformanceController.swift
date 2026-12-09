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

    private let archive: PerformanceArchive
    private let sample: @Sendable () async -> PerformanceReading
    private let stopSampling: @Sendable () async -> Void
    private var monitor: Task<Void, Never>?
    private var generation = 0
    private var visible = false
    private var historyVisible = false
    private var loadHistoryWhenIdle = false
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
    weak var integrations: IntegrationCoordinator?
    private var historyLink: String?

    convenience init() {
        let provider = PerformanceProvider()
        self.init(archive: .local, sample: { await provider.sample() }, stopSampling: { await provider.stop() })
    }

    init(archive: PerformanceArchive, sample: @escaping @Sendable () async -> PerformanceReading,
         stopSampling: @escaping @Sendable () async -> Void) {
        self.archive = archive
        self.sample = sample
        self.stopSampling = stopSampling
    }

    deinit { monitor?.cancel() }

    func setVisible(_ value: Bool) {
        guard visible != value else { return }
        visible = value
        if !value {
            latest = nil
            current = nil
            ownCurrent = nil
            live.removeAll()
            liveOrigin = nil
        }
        reconcile()
    }

    func setHistoryVisible(_ value: Bool) {
        guard historyVisible != value else { return }
        historyVisible = value
        if !value {
            loadHistoryWhenIdle = false
            sessions.removeAll()
            unreadable = 0
        } else if busy {
            loadHistoryWhenIdle = true
        } else {
            refreshArchive()
        }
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
        historyLink = integrations?.evidence(for: player)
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
                integrations?.notify(.recordingEnded)
            } catch { issue = "summary" }
        } else { issue = "empty" }
        recording.removeAll()
        reconcile()
    }

    func discard() {
        pending = nil
        historyLink = nil
        phase = .idle
    }

    func save(title: String, notes: String) {
        guard var session = pending else { return }
        session.title = String(title.prefix(80))
        session.notes = String(notes.prefix(400))
        let association = historyLink
        perform {
            try await self.archive.save(session)
            self.integrations?.saved(session, association: association)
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
            self.integrations?.removed(id)
            try await self.readArchive()
        }
    }

    func export(_ session: PerformanceSession, to url: URL, csv: Bool) {
        perform {
            try await Task.detached {
                let bytes = try csv ? Data(session.csv().utf8) : PerformanceArchive.exportJSON(session)
                try ConfigurationFiles.writePerformanceExport(bytes, to: url)
            }.value
            self.integrations?.notify(.exportCompleted)
        }
    }

    func refreshArchive() {
        guard historyVisible else { return }
        perform {
            try await self.readArchive()
        }
    }

    private func readArchive() async throws {
        guard historyVisible else { return }
        let history = try await archive.history()
        guard historyVisible else { return }
        sessions = history.sessions
        unreadable = history.unreadable
    }

    private func perform(_ action: @escaping @MainActor () async throws -> Void) {
        guard !busy else { return }
        busy = true
        issue = nil
        Task {
            defer {
                busy = false
                if loadHistoryWhenIdle {
                    loadHistoryWhenIdle = false
                    refreshArchive()
                }
            }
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
            let token = generation
            Task { if token == generation { await stopSampling() } }
            return
        }
        guard monitor == nil else { return }
        generation += 1
        let token = generation
        monitor = Task { [weak self, sample] in
            while !Task.isCancelled {
                let reading = await sample()
                guard let delay = self?.ingest(reading, generation: token) else { return }
                do { try await Task.sleep(nanoseconds: delay) }
                catch { return }
            }
        }
    }

    private func ingest(_ reading: PerformanceReading, generation token: Int) -> UInt64? {
        guard generation == token, !Task.isCancelled else { return nil }
        ingest(reading)
        let seconds = phase == .recording ? recordingInterval : max(interval, 1)
        return UInt64(seconds) * 1_000_000_000
    }

    private func ingest(_ reading: PerformanceReading) {
        if visible { latest = reading }
        let time = reading.timestampNS
        let own = reading.ferrublox.map { raw($0, time: time) }
        let ownPoint = own.flatMap { try? PerformanceEngine.point(previous: previousSelf, current: $0) }
        previousSelf = own
        if visible { ownCurrent = ownPoint }
        guard let process = reading.player else {
            previousPlayer = nil
            if visible {
                current = nil
                if !live.isEmpty { live.removeAll() }
                liveOrigin = nil
            }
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
        if visible {
            let base = liveOrigin ?? time
            liveOrigin = base
            let sample = LabSample(player: point.relative(to: base), ferrublox: ownPoint?.relative(to: base),
                                   thermal: reading.thermal, pressure: reading.pressure)
            current = sample
            live.append(sample)
            if live.count > 120 { live.removeFirst(live.count - 120) }
        }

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
