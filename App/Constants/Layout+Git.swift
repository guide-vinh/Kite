import CoreGraphics

/// Sizes of the branch button and the branch popup (`docs/design/git/spec.md` §1–3).
extension Layout {
    // MARK: Branch button (sidebar header)

    /// Height of the button under the project name (spec: 22).
    static let branchButtonHeight: ScalableLength = 22
    /// Padding before the glyph (spec: 4).
    static let branchButtonLeadingPadding: ScalableLength = 4
    /// Padding after the chevron (spec: 6).
    static let branchButtonTrailingPadding: ScalableLength = 6
    /// Point size of the chevron (spec: 9).
    static let branchButtonChevronSize: ScalableLength = 9
    /// The keyboard focus ring outside the plate (spec: 2 pt `AccentColor`).
    static let branchButtonFocusRingWidth: CGFloat = 2
    /// The button's opacity in an inactive window (spec: 0.6, as the header).
    static let inactiveBranchButtonOpacity: Double = 0.6
    /// Height of the sun pill (spec: 16, radius `Layout.Radius.badge`).
    static let branchOperationPillHeight: ScalableLength = 16
    /// Horizontal padding inside the sun pill.
    static let branchOperationPillPadding: ScalableLength = 7

    // MARK: Popup card

    /// Width of the branch list card (spec: 560).
    static let branchPopupWidth: ScalableLength = 560
    /// Width of the progress card (spec: 420).
    static let branchProgressCardWidth: ScalableLength = 420
    /// Width of the card that says git refused or failed (spec: 480).
    static let branchRefusedCardWidth: ScalableLength = 480
    /// Width of the stash confirmation card (spec: 400).
    static let branchStashCardWidth: ScalableLength = 400
    /// The card is never wider than the window minus this on each side (spec: 80).
    static let branchPopupWindowMargin: ScalableLength = 80
    /// The space kept between the card and the window's edges.
    static let branchPopupEdgeMargin: ScalableLength = 8
    /// Space between the branch button and the card (spec: 8).
    static let branchPopupButtonGap: ScalableLength = 8
    /// The card's top edge when the sidebar is hidden: where it sits under the button (spec: y 96).
    static let branchPopupFallbackTop: ScalableLength = 96
    /// The card's leading edge after the rail when the sidebar is hidden: the header's inset.
    static let branchPopupFallbackLeading: ScalableLength = sidebarHeaderLeadingInset

    // MARK: Popup content

    /// Height of the query field row (spec: 44).
    static let branchPopupFieldHeight: ScalableLength = 44
    /// Point size of the query field's text (spec: 15).
    static let branchPopupFieldFontSize: CGFloat = TypeRamp.paneTitle
    /// Height of the section header (spec: 22).
    static let branchPopupSectionHeight: ScalableLength = 22
    /// Height of a branch row (spec: 40).
    static let branchPopupRowHeight: ScalableLength = 40
    /// Gap between a row's plate, its text and its date (spec: 10).
    static let branchPopupRowGap: ScalableLength = 10
    /// Gap between a row's name and its "current" pill.
    static let branchPopupPillGap: ScalableLength = 6
    /// Rows visible before the list scrolls.
    static let branchPopupVisibleRows: CGFloat = 6
    /// Height of the "current" pill.
    static let branchCurrentPillHeight: ScalableLength = 16
    /// Horizontal padding inside the "current" pill.
    static let branchCurrentPillPadding: ScalableLength = 6
    /// Height of the "No branch matches" block.
    static let branchPopupEmptyHeight: ScalableLength = 64
    /// Vertical padding of a validation, reason or limit line.
    static let branchPopupNoteVerticalPadding: ScalableLength = 5
    /// Gap between a validation line's glyph and its text.
    static let branchPopupNoteGap: ScalableLength = 6
    /// Padding inside the error row.
    static let branchPopupErrorPadding: ScalableLength = 8
    /// Height of the first bar of a loading row.
    static let branchSkeletonTitleHeight: ScalableLength = 10
    /// Height of the second bar of a loading row.
    static let branchSkeletonDetailHeight: ScalableLength = 8
    /// Width of the first bar of a loading row.
    static let branchSkeletonTitleWidth: ScalableLength = 180
    /// Width of the second bar of a loading row.
    static let branchSkeletonDetailWidth: ScalableLength = 280
    /// A disabled create row's opacity (spec: 0.45).
    static let branchCreateDisabledOpacity: Double = 0.45
    /// The selected row's trailing date (spec: white @ 0.80).
    static let branchSelectedDateOpacity: Double = 0.80
    /// A row that cannot be switched to during a merge or rebase (UX2-43: 0.6 read as enabled; 0.4 reads as blocked
    /// and still names the branch).
    static let branchBlockedRowOpacity: Double = 0.4

    // MARK: Switch cards

    /// Padding inside the progress, refused and stash cards.
    static let branchCardPadding: ScalableLength = 14
    /// Space between the blocks of a card.
    static let branchCardSpacing: ScalableLength = 10
    /// The glyph plate of a card's title.
    static let branchCardPlateSize: ScalableLength = 30
    /// Gap between a card's plate and its title.
    static let branchCardTitleGap: ScalableLength = 10
    /// Height of the indeterminate progress bar (spec: 4).
    static let branchProgressBarHeight: ScalableLength = 4
    /// The moving part of the progress bar, as a fraction of its track.
    static let branchProgressBarFraction: CGFloat = 0.38
    /// Padding inside the error strip.
    static let branchStripPadding: ScalableLength = 10
    /// Height of a conflicting file's row (spec: 24).
    static let branchConflictRowHeight: ScalableLength = 24
    /// Width of a conflicting file's status letter column.
    static let branchConflictLetterWidth: ScalableLength = 12
    /// Height of the box that shows git's raw output before it scrolls.
    static let branchOutputMaxHeight: ScalableLength = 120
    /// Padding inside that box.
    static let branchOutputPadding: ScalableLength = 8
    /// Gap between a button's title and its key cap.
    static let branchCardKeyCapGap: ScalableLength = 8
}
