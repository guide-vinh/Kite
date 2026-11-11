import CoreGraphics

/// Sizes of the failed-command mark (brief 49 Peer 4, FR-TERM-24; CLAUDE.md §4: no inline numbers). The mark sits in
/// the padding left of the terminal's first column: the App insets the terminal by
/// `Layout.terminalContentHorizontalPadding` (16 pt), so `gutterWidth` must stay within it.
enum TerminalFailureMarkLayout {
    /// The strip left of the view's first column the marks are drawn in (and that shows their tooltip).
    static let gutterWidth: CGFloat = 12
    /// The bar's width.
    static let barWidth: CGFloat = 3
    /// Space between the bar and the first column.
    static let barInset: CGFloat = 4
    /// The bar is this much shorter than its row at the top and the bottom, so bars of adjacent rows stay apart.
    static let barVerticalInset: CGFloat = 1
    /// Rounded ends: half the bar's width.
    static let barCornerRadius: CGFloat = barWidth / 2
}
