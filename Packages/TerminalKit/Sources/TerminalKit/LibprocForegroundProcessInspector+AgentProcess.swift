import CoreKit
import Darwin
import Foundation

/// The Claude Code or Codex process of a pty's foreground group (step 52): its pid, its start time from
/// `proc_pidinfo(PROC_PIDTBSDINFO)` and its kind by `AgentExecutableRule`. Only the resolved executable path is read,
/// never the arguments; neither the path nor the pid is logged.
public extension LibprocForegroundProcessInspector {
    /// `@concurrent`: the system calls run on the global concurrent executor, never on the caller's actor.
    @concurrent
    func agentProcess(shellPID: Int32, terminalDescriptor: Int32) async -> AgentProcessIdentity? {
        defer {
            if terminalDescriptor >= 0 {
                close(terminalDescriptor)
            }
        }
        guard terminalDescriptor >= 0 else {
            return nil
        }
        let group = tcgetpgrp(terminalDescriptor)
        guard group > 0, group != shellPID else {
            return nil
        }
        return Self.agentProcess(inGroup: group)
    }
}

extension LibprocForegroundProcessInspector {
    /// The first agent of `group` in pid order (the launcher before the processes it starts), with its start time;
    /// `nil` when no member is an agent or its start time cannot be read.
    static func agentProcess(inGroup group: pid_t) -> AgentProcessIdentity? {
        let members = (processIDs(inGroup: group) ?? [group]).sorted().compactMap { pid in
            executable(of: pid).map { (pid: pid, path: $0.path) }
        }
        guard let agent = firstAgent(among: members), let startedAt = startTime(of: agent.pid) else {
            return nil
        }
        return AgentProcessIdentity(pid: agent.pid, startedAt: startedAt, kind: agent.kind)
    }

    /// The first member, in the given order, whose path names an agent; Claude wins over Codex in one path.
    static func firstAgent(among members: [(pid: pid_t, path: String)]) -> (pid: pid_t, kind: AgentToolKind)? {
        for member in members {
            let agents = AgentExecutableRule.agents(executablePath: member.path)
            if agents.contains(.claude) {
                return (member.pid, .claude)
            }
            if agents.contains(.codex) {
                return (member.pid, .codex)
            }
        }
        return nil
    }

    /// When `pid` started (`pbi_start_tvsec` + `pbi_start_tvusec`), or `nil` when it cannot be read (no such
    /// process, or another user's).
    static func startTime(of pid: pid_t) -> Date? {
        guard pid > 0 else {
            return nil
        }
        var info = proc_bsdinfo()
        let size = Int32(MemoryLayout<proc_bsdinfo>.size)
        guard proc_pidinfo(pid, PROC_PIDTBSDINFO, 0, &info, size) == size else {
            return nil
        }
        let seconds = TimeInterval(info.pbi_start_tvsec) + TimeInterval(info.pbi_start_tvusec) / microsecondsPerSecond
        return Date(timeIntervalSince1970: seconds)
    }

    private static let microsecondsPerSecond: TimeInterval = 1_000_000
}
