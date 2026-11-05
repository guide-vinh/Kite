import TerminalCore

/// The selection as the renderer draws it (brief T11 B, TE-IN-09): the selection over absolute line numbers and the
/// absolute line of the view's first row, so drawn row `index` is line `firstLine + index`.
struct TerminalSelectionDrawState: Sendable, Equatable {
    let selection: TerminalSelection
    let firstLine: Int
}
