/// What a terminal session reports about the program in it, parsed once from its output on both engines (step 50 A3).
/// The bell keeps its own path (`TerminalSession.onBell`).
public enum TerminalAgentSignal: Sendable, Equatable {
    /// OSC 9;4.
    case progress(TerminalAgentProgress)
    /// Plain OSC 9 (text) or OSC 777 `notify`: the program asks for the user.
    case attention(TerminalAgentMessage)
    /// The program wrote output (at most once per chunk the session reads); keeps a "working" state from going stale.
    case output
}
