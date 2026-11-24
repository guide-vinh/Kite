import CoreGraphics

/// Sizes of the sessions board (G3): its rows reuse the menu bar row's pieces and sizes (`Layout+MenuBar`); these are
/// the board's own. Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// Above and below a board row's three lines.
    static let sessionsBoardRowVerticalPadding: ScalableLength = 7
    /// The Review button's height: a small chip on the row's third line.
    static let sessionsBoardReviewHeight: ScalableLength = 18
    /// The Review button's horizontal padding.
    static let sessionsBoardReviewPadding: ScalableLength = 7
    /// Above the first row and below the last.
    static let sessionsBoardListInset: ScalableLength = 6
    /// The card form's list: the tallest it grows before it scrolls (about six rows at Medium).
    static let sessionsBoardCardListMaxHeight: ScalableLength = 400
    /// The card form's title row.
    static let sessionsBoardCardTitleHeight: ScalableLength = 40
    /// The empty state's height.
    static let sessionsBoardEmptyHeight: ScalableLength = 72
}
