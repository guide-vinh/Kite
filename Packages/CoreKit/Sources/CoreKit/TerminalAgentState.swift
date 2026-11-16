/// Whether the agent (or any program) in a terminal tab is working, needs the user or is idle (step 50 A3). Computed
/// by the App from `TerminalAgentSignal`s and the bell; read by the tab marks and the menu bar, never recomputed there.
public enum TerminalAgentState: Sendable, Equatable {
    case idle
    /// OSC 9;4 set, indeterminate, error or warning, and output since then within the stale interval. `progress` is
    /// the last percentage the program sent, `nil` when unknown.
    case working(progress: Int?)
    /// A bell, OSC 9 or OSC 777 (or a long command's end) in a tab the user did not see; cleared once seen or typed in.
    case needsAttention
}
