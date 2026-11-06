import CoreGraphics

/// Sizes of the Changes panel and the discard card (`docs/design/git/spec.md` §4, §5).
extension Layout {
    /// A section header (spec: 24).
    static let changeSectionHeaderHeight: ScalableLength = 24
    /// The status letter's column (spec: 12; a conflict's 16 pt plate is `statusBadgeSize`).
    static let changeLetterColumn: ScalableLength = 12
    /// A section header's title, after the list's own inset: level with the rows' letters (measured on the renders).
    static let changeHeaderLeadingPadding: ScalableLength = 2
    /// A section header's link, before the list's own inset: 12 pt inside the row plate's edge, as in G05.
    static let changeHeaderTrailingPadding: ScalableLength = 18
    /// A row action's square (spec: 20).
    static let changeActionSize: ScalableLength = 20
    /// Gap between two row actions.
    static let changeActionGap: ScalableLength = 2
    /// A destructive button while pressed.
    static let destructiveButtonPressedOpacity: Double = 0.8
    /// Width of the discard card (spec: 440).
    static let discardCardWidth: ScalableLength = 440
}
