import SwiftUI

/// Type of the branch button and the branch popup (`docs/design/git/spec.md` §1–3).
extension Typography {
    /// The branch button's chevron (9).
    static let branchButtonChevron = FontToken.glyph(Layout.branchButtonChevronSize)
    /// The sun pill's text (10.5 semibold).
    static let branchOperationPill = FontToken(size: TypeRamp.caption, weight: .semibold)
    /// The query field's glyph (15).
    static let branchPopupFieldGlyph = FontToken(size: TypeRamp.paneTitle)
    /// The section header's title (11 semibold).
    static let branchPopupSection = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// The section header's trailing "by recent commit" (10.5).
    static let branchPopupSectionDetail = FontToken(size: TypeRamp.caption)
    /// A row's branch name (13 medium).
    static let branchRowName = FontToken(size: TypeRamp.body, weight: .medium)
    /// A row's last commit subject and date (11).
    static let branchRowDetail = FontToken(size: TypeRamp.secondary)
    /// A row's glyph on its plate (13).
    static let branchRowGlyph = FontToken(size: TypeRamp.body)
    /// The "current" pill (10.5 semibold).
    static let branchCurrentPill = FontToken(size: TypeRamp.caption, weight: .semibold)
    /// The name inside the create row's title (SF Mono 12.5).
    static let branchCreateName = FontToken(size: TypeRamp.tab, design: .monospaced)
    /// A validation line (11).
    static let branchValidation = FontToken(size: TypeRamp.secondary)
    /// A validation line's glyph (12).
    static let branchValidationGlyph = FontToken(size: TypeRamp.small)
    /// The empty state's title (13 semibold).
    static let branchEmptyTitle = FontToken(size: TypeRamp.body, weight: .semibold)
    /// The empty state's message and the error row (11.5).
    static let branchEmptyMessage = FontToken(size: TypeRamp.hint)
    /// The error row's Retry link (11.5 medium).
    static let branchRetry = FontToken(size: TypeRamp.hint, weight: .medium)
    /// A card's title (14 semibold).
    static let branchCardTitle = FontToken(size: TypeRamp.compactTitle, weight: .semibold)
    /// A card's sentences (12).
    static let branchCardBody = FontToken(size: TypeRamp.small)
    /// A card's hint under the strip (11.5).
    static let branchCardHint = FontToken(size: TypeRamp.hint)
    /// A card's plate glyph (17).
    static let branchCardGlyph = FontToken(size: TypeRamp.field)
    /// A Changes section's title (11 semibold).
    static let changeSectionTitle = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// A Changes section's trailing link (11 medium).
    static let changeSectionLink = FontToken(size: TypeRamp.secondary, weight: .medium)
    /// "Nothing staged" (12).
    static let changeNothingStaged = FontToken(size: TypeRamp.small)
    /// A row action's glyph (13).
    static let changeActionGlyph = FontToken(size: TypeRamp.body)
    /// Git's raw output (SF Mono 11).
    static let branchRawOutput = FontToken(size: TypeRamp.secondary, design: .monospaced)
}
