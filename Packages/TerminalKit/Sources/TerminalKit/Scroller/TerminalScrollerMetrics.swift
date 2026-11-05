import CoreGraphics

/// What the overlay scroller shows (brief TS), engine-agnostic: whether there is anything to scroll, where the view
/// is (`position` 0 = oldest line at the top, 1 = live bottom) and how much of the content it shows
/// (`knobProportion`). Built by pure functions from SwiftTerm's public scroll values and from the own grid's
/// viewport.
struct TerminalScrollerMetrics: Sendable, Equatable {
    /// There are lines above or below the view the user can scroll to.
    var canScroll: Bool
    /// 0 … 1: the top of the content … the live bottom.
    var position: Double
    /// The visible fraction of the content, 0 when nothing can be scrolled.
    var knobProportion: CGFloat

    /// Nothing to scroll (no scrollback yet, or the alternate screen).
    static let unscrollable = TerminalScrollerMetrics(canScroll: false, position: 0, knobProportion: 0)

    /// From SwiftTerm's public `canScroll`, `scrollPosition` and `scrollThumbsize` (`AppleTerminalView.swift`), the
    /// values its own scroller showed.
    static func swiftTerm(canScroll: Bool, scrollPosition: Double, thumbSize: CGFloat) -> TerminalScrollerMetrics {
        guard canScroll else {
            return .unscrollable
        }
        return TerminalScrollerMetrics(
            canScroll: true,
            position: min(max(scrollPosition, 0), 1),
            knobProportion: min(max(thumbSize, TerminalScrollerLayout.minimumKnobProportion), 1)
        )
    }

    /// From the own grid's viewport: the scrollback lines are above the screen; the view is `scrollOffset` lines up.
    static func grid(_ viewport: TerminalViewport) -> TerminalScrollerMetrics {
        let lines = viewport.lines
        guard !lines.isAlternateScreen, lines.scrollbackCount > 0, lines.rows > 0 else {
            return .unscrollable
        }
        let scrollback = lines.scrollbackCount
        let proportion = CGFloat(lines.rows) / CGFloat(lines.rows + scrollback)
        return TerminalScrollerMetrics(
            canScroll: true,
            position: Double(scrollback - viewport.scrollOffset) / Double(scrollback),
            knobProportion: max(proportion, TerminalScrollerLayout.minimumKnobProportion)
        )
    }

    /// The lines `TerminalViewport.scroll(by:)` must move (positive = up) so a knob dragged to `position` (0 … 1)
    /// shows the matching top line, rounded to a whole line.
    static func gridScrollDelta(toPosition position: Double, in viewport: TerminalViewport) -> Int {
        let scrollback = viewport.lines.isAlternateScreen ? 0 : viewport.lines.scrollbackCount
        let clamped = min(max(position, 0), 1)
        let targetOffset = scrollback - Int((clamped * Double(scrollback)).rounded())
        return targetOffset - viewport.scrollOffset
    }
}
