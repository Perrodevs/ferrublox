import AppKit
import Darwin
import Dispatch
import Foundation

public struct ProcessPerformanceReading: Equatable, Sendable {
    public let pid: Int32
    /// Process incarnation, in microseconds since the Unix epoch.
    public let startUS: UInt64
    /// Cumulative user and kernel CPU time across all threads.
    public let cpuTimeNS: UInt64
    public let residentBytes: UInt64
}

public struct PerformanceReading: Sendable {
    public let timestampNS: UInt64
    public let player: ProcessPerformanceReading?
    public let playerVersion: String?
    public let playerState: String
    public let ferrublox: ProcessPerformanceReading?
    public let thermal: String
    public let pressure: String
}

// No sampling timer. The UI or recorder controls when a snapshot is needed.
public actor PerformanceProvider {
    private let regularPIDs: () -> [Int32]
    private let verifiedSession: (Int32) -> RobloxSession?
    private let readProcess: (Int32) -> ProcessPerformanceReading?
    private var pressureEvents: DispatchSourceMemoryPressure?
    private var latestEvent = "unknown"
    private var generation: UInt = 0

    public init() {
        regularPIDs = {
            NSRunningApplication.runningApplications(withBundleIdentifier: RobloxInspector.playerID)
                .filter { !$0.isTerminated && $0.activationPolicy == .regular }
                .map(\.processIdentifier)
        }
        verifiedSession = { pid in
            guard let app = NSRunningApplication(processIdentifier: pid),
                  app.bundleIdentifier == RobloxInspector.playerID,
                  let process = PlayerWorkspace.observations([app]).first,
                  process.isRegular else { return nil }
            return process.session
        }
        readProcess = Self.counters
    }

    init(
        regularPIDs: @escaping () -> [Int32],
        verifiedSession: @escaping (Int32) -> RobloxSession?,
        readProcess: @escaping (Int32) -> ProcessPerformanceReading?
    ) {
        self.regularPIDs = regularPIDs
        self.verifiedSession = verifiedSession
        self.readProcess = readProcess
    }

    /// Transient identity for associating a saved recording with a verified launch record.
    public static func verifiedStart(of expected: RobloxSession) -> UInt64? {
        guard let before = counters(expected.pid),
              let app = NSRunningApplication(processIdentifier: expected.pid),
              app.bundleIdentifier == RobloxInspector.playerID,
              let observed = PlayerWorkspace.observations([app]).first,
              observed.isRegular, observed.session == expected,
              let after = counters(expected.pid), before.startUS == after.startUS else { return nil }
        return after.startUS
    }

    public func sample() -> PerformanceReading {
        let pids = regularPIDs()
        let session: RobloxSession?
        let player: ProcessPerformanceReading?
        // Bracket the signing check. A new incarnation sharing a PID must never inherit its predecessor's identity.
        if pids.count == 1, let pid = pids.first, let before = readProcess(pid),
           let verified = verifiedSession(pid), verified.pid == pid, let after = readProcess(pid),
           before.startUS == after.startUS {
            session = verified
            player = after
        } else {
            session = nil
            player = nil
        }
        return PerformanceReading(
            timestampNS: DispatchTime.now().uptimeNanoseconds, player: player,
            playerVersion: session?.version,
            playerState: player != nil ? "running" : (pids.isEmpty ? "notRunning" : "unavailable"),
            ferrublox: readProcess(getpid()), thermal: Self.thermalState(),
            pressure: pressure()
        )
    }

    public func stop() {
        generation &+= 1
        pressureEvents?.cancel()
        pressureEvents = nil
        latestEvent = "unknown"
    }

    deinit { pressureEvents?.cancel() }

    private static let timebase: mach_timebase_info_data_t = {
        var info = mach_timebase_info_data_t()
        _ = mach_timebase_info(&info)
        return info
    }()

    static func counters(_ pid: Int32) -> ProcessPerformanceReading? {
        guard pid > 0 else { return nil }
        var info = proc_taskallinfo()
        let size = Int32(MemoryLayout<proc_taskallinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTASKALLINFO, 0, &info, size) == size,
              info.pbsd.pbi_pid == UInt32(pid),
              info.pbsd.pbi_start_tvusec < 1_000_000 else { return nil }
        let (seconds, secondsOverflow) = info.pbsd.pbi_start_tvsec.multipliedReportingOverflow(by: 1_000_000)
        let (start, startOverflow) = seconds.addingReportingOverflow(info.pbsd.pbi_start_tvusec)
        let (ticks, cpuOverflow) = info.ptinfo.pti_total_user.addingReportingOverflow(info.ptinfo.pti_total_system)
        guard !secondsOverflow, !startOverflow, !cpuOverflow,
              let ns = nanoseconds(ticks, numerator: timebase.numer, denominator: timebase.denom)
        else { return nil }
        return ProcessPerformanceReading(pid: pid, startUS: start, cpuTimeNS: ns, residentBytes: info.ptinfo.pti_resident_size)
    }

    static func nanoseconds(_ ticks: UInt64, numerator: UInt32, denominator: UInt32) -> UInt64? {
        guard numerator > 0, denominator > 0 else { return nil }
        let product = ticks.multipliedFullWidth(by: UInt64(numerator))
        guard product.high < UInt64(denominator) else { return nil }
        return UInt64(denominator).dividingFullWidth(product).quotient
    }

    private static func thermalState() -> String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return "nominal"
        case .fair: return "fair"
        case .serious: return "serious"
        case .critical: return "critical"
        @unknown default: return "unknown"
        }
    }

    private func pressure() -> String {
        // XNU exports dispatch masks here on macOS. Some OS versions may hide the snapshot.
        var mask: UInt32 = 0
        var size = MemoryLayout<UInt32>.size
        if sysctlbyname("kern.memorystatus_vm_pressure_level", &mask, &size, nil, 0) == 0,
           size == MemoryLayout<UInt32>.size {
            return Self.level(DispatchSource.MemoryPressureEvent(rawValue: UInt(mask)))
        }
        // Public event API fallback. An initial normal level cannot be inferred from silence.
        if pressureEvents == nil {
            let source = DispatchSource.makeMemoryPressureSource(eventMask: [.normal, .warning, .critical], queue: .global(qos: .utility))
            let token = generation
            source.setEventHandler { [weak self, weak source] in
                guard let event = source?.data else { return }
                Task { await self?.acceptPressureEvent(event, generation: token) }
            }
            pressureEvents = source
            source.activate()
        }
        return latestEvent
    }

    private func acceptPressureEvent(_ event: DispatchSource.MemoryPressureEvent, generation token: UInt) {
        if token == generation { latestEvent = Self.level(event) }
    }

    static func level(_ event: DispatchSource.MemoryPressureEvent) -> String {
        // A coalesced event does not establish which transition occurred last.
        switch event {
        case .normal: return "normal"
        case .warning: return "warning"
        case .critical: return "critical"
        default: return "unknown"
        }
    }
}
