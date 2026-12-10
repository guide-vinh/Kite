import Darwin
import Foundation
import os

/// Measures cold launch (CLAUDE.md §7): the time from **process start** to the first window's content appearing.
/// Records once per process: logs `Launch: first window after <ms> ms` with the app logger and emits the
/// `FirstWindow` signpost event. `scripts/measure-launch.sh` (`make perf-launch`) reads the log line.
@MainActor
final class LaunchTimer {
    /// Name of the signpost event emitted when the first window appears.
    static let firstWindowSignpost: StaticString = "FirstWindow"

    private let processStart: @Sendable () -> Date?
    private let now: @Sendable () -> Date
    private let logger: Logger
    private let signposter: OSSignposter
    private var hasRecorded = false

    /// `processStart` and `now` are injectable for tests; by default the kernel's start time of this process and
    /// the wall clock (the kernel reports the start time on the wall clock too).
    init(
        logger: Logger,
        processStart: @escaping @Sendable () -> Date? = { LaunchTimer.processStartDate(pid: getpid()) },
        now: @escaping @Sendable () -> Date = { Date() }
    ) {
        self.logger = logger
        signposter = OSSignposter(logger: logger)
        self.processStart = processStart
        self.now = now
    }

    /// The time from `start` to `end`; zero if the clock went backwards.
    nonisolated static func elapsed(from start: Date, to end: Date) -> Duration {
        .seconds(max(0, end.timeIntervalSince(start)))
    }

    /// Records the first window. Returns the elapsed time on the first call; `nil` on later calls or when the
    /// process start time cannot be read (then it logs that instead).
    @discardableResult
    func recordFirstWindow() -> Duration? {
        guard !hasRecorded else { return nil }
        hasRecorded = true
        signposter.emitEvent(Self.firstWindowSignpost)
        guard let start = processStart() else {
            logger.error("Launch: the process start time could not be read")
            return nil
        }
        let elapsed = Self.elapsed(from: start, to: now())
        let milliseconds = Int(elapsed.inMilliseconds.rounded())
        logger.notice("Launch: first window after \(milliseconds, privacy: .public) ms")
        return elapsed
    }

    /// The start time of process `pid` from the kernel (`sysctl` `KERN_PROC_PID`, `kp_proc.p_starttime`).
    nonisolated static func processStartDate(pid: pid_t) -> Date? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        let result = mib.withUnsafeMutableBufferPointer { buffer in
            sysctl(buffer.baseAddress, u_int(buffer.count), &info, &size, nil, 0)
        }
        guard result == 0, size == MemoryLayout<kinfo_proc>.stride else { return nil }
        let start = info.kp_proc.p_un.__p_starttime
        guard start.tv_sec > 0 else { return nil }
        let seconds = TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / microsecondsPerSecond
        return Date(timeIntervalSince1970: seconds)
    }

    private nonisolated static let microsecondsPerSecond: TimeInterval = 1_000_000
}
