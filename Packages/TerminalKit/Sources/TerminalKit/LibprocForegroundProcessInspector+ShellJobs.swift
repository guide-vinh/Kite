import CoreKit
import Darwin

/// FIXBASICS: what else closing a session ends while its shell is in the foreground. Closing hangs up the shell, which
/// ends its jobs: a background job (`sleep 300 &`), one stopped with ⌃Z, or one the shell waits for
/// (`sleep 300 & wait`, where the foreground group is the shell's own). Terminal.app asks before closing a shell with
/// such children; so does Kite. Only `proc_listpids` and `proc_pidpath` / `proc_name`; no path, argument or pid is
/// logged.
public extension LibprocForegroundProcessInspector {
    /// `@concurrent`: the system calls run on the global concurrent executor, never on the caller's actor.
    @concurrent
    func shellJobs(shellPID: Int32) async -> TerminalForegroundActivity {
        Self.activity(ofChildren: Self.childIDs(of: shellPID))
    }
}

extension LibprocForegroundProcessInspector {
    /// `.idle` without children, else `.running` with their names (a child that ended meanwhile is left out).
    static func activity(ofChildren children: [pid_t]) -> TerminalForegroundActivity {
        guard !children.isEmpty else {
            return .idle
        }
        let processes = processes(children)
        return .running(
            processNames: processes.names, includesClaude: processes.includesClaude,
            includesCodex: processes.includesCodex
        )
    }
}
