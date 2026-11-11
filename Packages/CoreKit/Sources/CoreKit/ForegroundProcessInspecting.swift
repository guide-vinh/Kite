import Foundation

/// Reads the foreground process group of a pty. Implemented in TerminalKit.
public protocol ForegroundProcessInspecting: Sendable {
    /// `terminalDescriptor` is a descriptor the inspector OWNS and must close (a `dup` of the pty master).
    /// Implementations run their system calls off the main actor.
    func activity(shellPID: Int32, terminalDescriptor: Int32) async -> TerminalForegroundActivity
    /// The current folder of the process `shellPID` (the shell of a session), or `nil` when it cannot be read (the
    /// process ended, or no permission). Implementations run their system calls off the main actor.
    func workingDirectory(shellPID: Int32) async -> URL?
}
