import CoreKit

/// What closing the session would end (FIXBASICS), read like `foregroundActivity()`: the foreground job when the shell
/// is not in the foreground, else the shell's child processes (background, stopped or waited-for jobs). `.idle`
/// before the spawn returned, after `terminate()` and after the exit.
extension KiteTerminalSession: ShellJobReporting {
    public func closingActivity() async -> TerminalForegroundActivity {
        let foreground = await foregroundActivity()
        guard foreground == .idle, state == .running, let terminal else {
            return foreground
        }
        return await foregroundInspector.shellJobs(shellPID: terminal.pid)
    }
}
