/// What `TerminalResizeCoalescing.submit` asks the caller to do with a new grid.
enum TerminalResizeDecision: Equatable, Sendable {
    /// Send this grid to the PTY now (leading edge).
    case sendNow(TerminalResizeGrid)
    /// Schedule one trailing send after this delay; `trailingDidFire(generation:now:)` with this generation then says
    /// what to send.
    case scheduleTrailing(after: Duration, generation: Int)
    /// Nothing to do: the grid is already sent, folded into the scheduled trailing send, or the session ended.
    case none
}
