import TerminalCore

/// One frame taken from the engine with the state it came from, all read under one lock
/// (`TerminalEngine.takeFrame(withScreen:)`).
struct TerminalTakenFrame: Sendable {
    let frame: TerminalFrame
    /// The line numbers of the same state.
    let lines: TerminalLineNumbers
    /// A copy of the same screen, only when the view has a selection to check (brief KE-A fix round 1).
    let screen: TerminalScreen?
}
