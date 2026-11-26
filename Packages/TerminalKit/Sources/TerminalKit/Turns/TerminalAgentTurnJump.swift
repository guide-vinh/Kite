/// The last Previous / Next Agent Turn jump of a view (G7): the turn it landed on and the view's top line after it.
/// The next jump steps from that turn while the view's top line is unchanged (`TerminalAgentTurns.Origin.chained`).
struct TerminalAgentTurnJump: Equatable {
    let turnLine: Int
    let topLine: Int
}
