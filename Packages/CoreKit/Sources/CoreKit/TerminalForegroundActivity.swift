/// What runs in the foreground of a terminal session's pty.
public enum TerminalForegroundActivity: Sendable, Equatable {
    /// The login shell itself is the foreground process group, or no live process (not started / exited).
    case idle
    /// Another process group is in the foreground. Names are unique, in pid order; empty when none could be read.
    case running(processNames: [String])
}
