import Foundation

/// A terminal session that can tell what closing it would end (FIXBASICS, like Terminal.app): the foreground job, or,
/// with the shell itself in the foreground, the shell's other child processes, such as a background job (`cmd &`), a
/// job stopped with ⌃Z, or one the shell waits for (`cmd & wait`). Closing a session hangs up its shell, which ends
/// them all. A separate protocol so existing `TerminalSession` conformers stay unchanged; the app asks with `as?`.
@MainActor
public protocol ShellJobReporting: AnyObject {
    /// `.running` with the names of what closing would end: the foreground group when it is not the shell's, else the
    /// shell's child processes; `.idle` when there are none, before `start()`, after the shell ended or when it
    /// cannot be read. Implementations run their system calls off the main actor.
    func closingActivity() async -> TerminalForegroundActivity
}
