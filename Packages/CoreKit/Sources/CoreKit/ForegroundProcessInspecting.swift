/// Reads the foreground process group of a pty. Implemented in TerminalKit.
public protocol ForegroundProcessInspecting: Sendable {
    /// `terminalDescriptor` is a descriptor the inspector OWNS and must close (a `dup` of the pty master).
    /// Implementations run their system calls off the main actor.
    func activity(shellPID: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity
}
