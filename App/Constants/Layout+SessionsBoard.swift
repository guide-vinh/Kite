import CoreGraphics

/// Sizes of the sessions board's card (G3): its rows reuse the menu bar row's pieces and sizes (`Layout+MenuBar`);
/// these are the board's own. Scalable lengths follow the UI text size (ADR 0036).
extension Layout {
    /// Above and below a board row's three lines.
    static let sessionsBoardRowVerticalPadding: ScalableLength = 7
    /// The Review button's height: a small chip in the row's trailing column.
    static let sessionsBoardReviewHeight: ScalableLength = 20
    /// The Review button's horizontal padding.
    static let sessionsBoardReviewPadding: ScalableLength = 8
    /// Between a row's lines and its Review column.
    static let sessionsBoardReviewGap: ScalableLength = 12
    /// Above the first row and below the last.
    static let sessionsBoardListInset: ScalableLength = 6
    /// The list's tallest before it scrolls when the window has more room (about seven rows at Medium); a shorter
    /// window limits it first (`PopupGeometry.room`).
    static let sessionsBoardListMaxHeight: ScalableLength = 480
    /// The card's title row.
    static let sessionsBoardTitleHeight: ScalableLength = 40
    /// The line under the list that says why the selected row cannot be reviewed.
    static let sessionsBoardNoteHeight: ScalableLength = 28
    /// The empty state's height.
    static let sessionsBoardEmptyHeight: ScalableLength = 72
}
