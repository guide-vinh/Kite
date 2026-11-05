import Foundation

/// What a selection snaps to (brief T11 A6, TE-IN-09): click count 1, 2 and 3.
public enum TerminalSelectionGranularity: Sendable, Equatable {
    /// Cell by cell (drag).
    case character
    /// Whole words (double-click): runs of word characters, or of blanks.
    case word
    /// Whole logical lines (triple-click), following soft wraps.
    case line
}
