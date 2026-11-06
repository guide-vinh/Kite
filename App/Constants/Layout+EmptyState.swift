import CoreGraphics

/// The Floating Glass empty states (`docs/design/floating-glass/spec.md` §2, handoff item 10) and their buttons.
extension Layout {
    /// The editor empty state's glyph plate (56 pt, radius `Radius.paneEmptyStatePlate`).
    static let paneEmptyStatePlateSize: ScalableLength = 56
    /// The terminal and sidebar empty states' glyph plate (48 pt, radius `Radius.compactEmptyStatePlate`).
    static let compactEmptyStatePlateSize: ScalableLength = 48
    /// The editor empty state's glyph.
    static let paneEmptyStateGlyphSize: ScalableLength = 24
    /// The terminal and sidebar empty states' glyph.
    static let compactEmptyStateGlyphSize: ScalableLength = 22
    /// Space between the glyph plate and the title.
    static let emptyStatePlateGap: ScalableLength = 12
    /// Space between the title and the sentence.
    static let emptyStateTextGap: ScalableLength = 6
    /// Space between the sentence and the hints or buttons.
    static let emptyStateActionsGap: ScalableLength = 14
    /// Space between two buttons, or between two key cap hints.
    static let emptyStateItemGap: ScalableLength = 16
    /// Space between a hint's key cap and its label.
    static let emptyStateHintGap: ScalableLength = 6
    /// Side padding around the editor's (pane) stack.
    static let emptyStateSidePadding: ScalableLength = 24
    /// Side padding around a compact stack (terminal and sidebar; Fable's review of piece C).
    static let compactEmptyStateSidePadding: ScalableLength = 16
    /// Space between the navigator and a sidebar empty state, which sits at the top (`EmptyStatePlacement.sidebarTop`).
    static let emptyStateSidebarTopPadding: ScalableLength = 48
    /// Height of an empty state button (spec §5: buttons 28 pt, radius `Radius.chip`).
    static let emptyStateButtonHeight: ScalableLength = 28
    /// Side padding inside an empty state button.
    static let emptyStateButtonPadding: ScalableLength = 12
    /// Space between a button's glyph, title and shortcut.
    static let emptyStateButtonInnerGap: ScalableLength = 6
    /// The empty state glyph plate's 1 pt `Separator` edge, and a primary button's inner edge.
    static let emptyStatePlateStrokeWidth: CGFloat = 1
}

extension Layout {
    /// A disabled primary button (spec §9: 0.4).
    static let primaryButtonDisabledOpacity: Double = 0.4
    /// A disabled secondary button or link (spec §9: 0.45).
    static let secondaryButtonDisabledOpacity: Double = 0.45
}
