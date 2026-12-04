import CoreKit
import Darwin

/// UPDATEWAIT: whether the foreground job runs a command outside its own process group. Claude Code starts each tool
/// command (and each background task) in a new session (`setsid`), so a 15-minute script it runs is a child of the
/// agent but not a member of the pty's foreground group; the helpers of an agent idle at its prompt (MCP servers,
/// `caffeinate`, a quick `git`) stay in the agent's group. Only `tcgetpgrp`, `proc_listpids` and `proc_pidinfo`; no
/// path, argument or pid is logged.
public extension LibprocForegroundProcessInspector {
    /// `@concurrent`: the system calls run on the global concurrent executor, never on the caller's actor.
    @concurrent
    func runsDetachedCommand(shellPID: Int32, terminalDescriptor: Int32) async -> Bool {
        defer {
            if terminalDescriptor >= 0 {
                close(terminalDescriptor)
            }
        }
        guard terminalDescriptor >= 0 else {
            return false
        }
        let group = tcgetpgrp(terminalDescriptor)
        guard group > 0, group != shellPID else {
            return false
        }
        return Self.runsDetachedCommand(group: group)
    }
}

extension LibprocForegroundProcessInspector {
    /// Whether a member of `group` has a child whose process group is another one (read now).
    static func runsDetachedCommand(group: pid_t) -> Bool {
        let members = processIDs(inGroup: group) ?? [group]
        let children = members.flatMap { member in
            childIDs(of: member).compactMap { child in processGroup(of: child).map { (pid: child, group: $0) } }
        }
        return hasDetachedChild(group: group, children: children)
    }

    /// The rule on its own: some child's group is not `group`.
    static func hasDetachedChild(group: pid_t, children: [(pid: pid_t, group: pid_t)]) -> Bool {
        children.contains { $0.group != group }
    }

    /// The pids whose parent is `pid`; empty when none or unreadable.
    static func childIDs(of pid: pid_t) -> [pid_t] {
        let byteCount = proc_listpids(UInt32(PROC_PPID_ONLY), UInt32(pid), nil, 0)
        guard byteCount > 0 else {
            return []
        }
        let stride = MemoryLayout<pid_t>.stride
        let capacity = Int(byteCount) / stride + ForegroundProcessLimits.extraProcessSlots
        var pids = [pid_t](repeating: 0, count: capacity)
        let filled = pids.withUnsafeMutableBytes { buffer in
            proc_listpids(UInt32(PROC_PPID_ONLY), UInt32(pid), buffer.baseAddress, Int32(buffer.count))
        }
        guard filled > 0 else {
            return []
        }
        return pids.prefix(Int(filled) / stride).filter { $0 > 0 }
    }

    /// The process group of `pid` (`pbi_pgid`), or `nil` when it cannot be read (ended, or another user's).
    static func processGroup(of pid: pid_t) -> pid_t? {
        guard pid > 0 else {
            return nil
        }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        return pid_t(info.pbi_pgid)
    }
}
