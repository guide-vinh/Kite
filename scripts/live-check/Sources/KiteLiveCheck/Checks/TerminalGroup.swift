/// Terminal, window and project checks (A–D, G–I, L–R, 42.7, 42.8; Peer 5 of LC1). They drive the copy through
/// `TerminalDriver` (built on `V1Workspace`); each one opens its own fixture projects and closes them at the end.
@MainActor
enum TerminalGroup {
    static func checks() -> [any Check] {
        [
            TerminalAboutCheck(),
            TerminalKeymapCheck(),
            TerminalAISessionCheck(),
            TerminalAIMissingCheck(),
            TerminalTypingCheck(id: "G", usesKiteEngine: false),
            TerminalTypingCheck(id: "H", usesKiteEngine: true),
            TerminalBellCheck(),
            TerminalOpenCurrentCheck(),
            TerminalRailBellCheck(),
            TerminalMaximizeCheck(),
            TerminalMaximizedBellCheck(),
            TerminalZoomCheck(),
            TerminalOverflowCheck(),
            TerminalNewWindowCheck(),
            TerminalDividerCheck(),
            TerminalCloseProjectCheck(),
        ]
    }
}
