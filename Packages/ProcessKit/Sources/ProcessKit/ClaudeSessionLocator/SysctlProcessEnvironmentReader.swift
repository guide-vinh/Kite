import CoreKit
import Darwin
import Foundation

/// Reads `CLAUDE_CONFIG_DIR` from a Claude Code process's `KERN_PROCARGS2` buffer (CHATVIEW; ADR 2026-12-02
/// claude-config-folder-from-the-process-environment): only a process of the current user that started when the
/// identity says. The buffer is handed to `ProcessArgumentsEnvironmentParser`, then wiped and dropped; nothing else
/// of it is kept. Failures answer `nil` and are logged by name and errno only, never with a value.
struct SysctlProcessEnvironmentReader: ProcessEnvironmentReading {
    let log: any AgentSessionFactsLogging

    func claudeConfigFolder(of process: AgentProcessIdentity) -> URL? {
        guard let owner = Self.owner(of: process) else {
            log.record(.processEnvironmentUnread(.noSuchProcess, errno: errno))
            return nil
        }
        guard owner == getuid() else {
            log.record(.processEnvironmentUnread(.otherUser, errno: 0))
            return nil
        }
        guard let size = argumentsMaxBytes() else {
            return nil
        }
        var buffer = [UInt8](repeating: 0, count: size)
        defer {
            buffer.withUnsafeMutableBytes { bytes in
                _ = memset_s(bytes.baseAddress, bytes.count, 0, bytes.count)
            }
        }
        var length = size
        var name: [Int32] = [CTL_KERN, KERN_PROCARGS2, process.pid]
        guard sysctl(&name, u_int(name.count), &buffer, &length, nil, 0) == 0 else {
            log.record(.processEnvironmentUnread(.sysctlFailed, errno: errno))
            return nil
        }
        return ProcessArgumentsEnvironmentParser.claudeConfigFolder(in: Array(buffer.prefix(min(length, size))))
    }

    /// The owner's uid of the process, when it runs and started within the tolerance of `process.startedAt` (a
    /// reused pid does not).
    private static func owner(of process: AgentProcessIdentity) -> uid_t? {
        guard process.pid > 0 else {
            return nil
        }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(process.pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        let started = TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / microsecondsPerSecond
        let tolerance = ProcessKitTiming.agentStartTimeTolerance / .seconds(1)
        guard abs(started - process.startedAt.timeIntervalSince1970) <= tolerance else {
            return nil
        }
        return info.pbi_uid
    }

    /// `kern.argmax`, the largest arguments + environment buffer, when it is usable.
    private func argumentsMaxBytes() -> Int? {
        var value: Int32 = 0
        var length = MemoryLayout<Int32>.size
        var name: [Int32] = [CTL_KERN, KERN_ARGMAX]
        guard sysctl(&name, u_int(name.count), &value, &length, nil, 0) == 0 else {
            log.record(.processEnvironmentUnread(.sysctlFailed, errno: errno))
            return nil
        }
        guard value > 0, Int(value) <= ProcessKitLimits.processArgumentsMaxBytes else {
            log.record(.processEnvironmentUnread(.bufferSize, errno: 0))
            return nil
        }
        return Int(value)
    }

    private static let microsecondsPerSecond: TimeInterval = 1_000_000
}
