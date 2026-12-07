import Darwin
import Foundation

/// A running process's owner and start from libproc; never its arguments.
struct ProcessBSDInfo: Sendable, Equatable {
    private static let microsecondsPerSecond: TimeInterval = 1_000_000

    let owner: uid_t
    let startedAt: Date

    /// `nil` when no such process runs, or it may not be looked at.
    init?(pid: Int32) {
        guard pid > 0 else {
            return nil
        }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        owner = info.pbi_uid
        startedAt = Date(
            timeIntervalSince1970: TimeInterval(info.pbi_start_tvsec)
                + TimeInterval(info.pbi_start_tvusec) / Self.microsecondsPerSecond
        )
    }
}
