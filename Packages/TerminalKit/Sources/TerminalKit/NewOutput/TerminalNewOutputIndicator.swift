import Foundation

/// Whether the "new output below" pill shows (brief KX-05): the view is scrolled up on the main screen and output
/// changed a screen row below it since. Pure value type; `TerminalGridView` hands it each frame and each viewport
/// change (`+NewOutput`).
///
/// - Set by a frame that changed a screen row the view does not show (below it) or scrolled new lines onto the
///   screen, while the view is scrolled up before and after the frame.
/// - Cleared as soon as the viewport is at the bottom, by any route (the pill, ⌘End, the wheel, the knob, typing), and
///   on the alternate screen (its viewport is always at the bottom).
/// - Output that arrives while the view is at the bottom never sets it.
struct TerminalNewOutputIndicator: Sendable, Equatable {
    /// The pill is shown.
    private(set) var isShown = false

    /// A frame changed the screen rows `changedRows` (screen row numbers) and, when `addedLines`, scrolled new lines
    /// onto the screen. `wasAtBottom` is the viewport's state before the frame, `viewport` the viewport after it.
    /// Returns true when `isShown` changed.
    @discardableResult
    mutating func noteOutput(
        changedRows: IndexSet, addedLines: Bool, wasAtBottom: Bool, viewport: TerminalViewport
    ) -> Bool {
        if follow(viewport) {
            return true
        }
        guard !isShown, !wasAtBottom, !viewport.isAtBottom else {
            return false
        }
        isShown = addedLines || changedRows.contains { viewport.viewRow(ofScreenRow: $0) == nil }
        return isShown
    }

    /// The viewport changed (a scroll, a return to live, a screen switch): hides at the bottom. Returns true when
    /// `isShown` changed.
    @discardableResult
    mutating func follow(_ viewport: TerminalViewport) -> Bool {
        guard isShown, viewport.isAtBottom else {
            return false
        }
        isShown = false
        return true
    }
}
