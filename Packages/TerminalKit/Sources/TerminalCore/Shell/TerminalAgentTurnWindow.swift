import Foundation

/// An agent turn being placed (G7): armed at a submitted prompt, it moves its candidate mark to the topmost row the
/// program prints on (`TerminalAgentTurnRule.movesCandidate`) until it is closed.
struct TerminalAgentTurnWindow: Sendable, Equatable {
    /// The absolute line of the screen's first row when the turn was armed: a candidate that scrolled into the
    /// scrollback since is at or after it.
    let firstLine: Int
    /// The foreground program was found to be an agent (`TerminalAgentTurnRule.keepsTurn`); closing then commits.
    var isConfirmed = false
    /// A candidate was placed (it may have left the screen since, which makes it final).
    var hasCandidate = false
    /// The candidate's screen row when last seen: a hint, checked before use (rows move as the screen scrolls).
    var candidateRow: Int?
}
