import SwiftUI

/// Floating Glass type for the popup cards (`docs/design/floating-glass/spec.md` §6, §2 "Popups"; piece E3).
extension Typography {
    /// The query field's text in Find in Files (17; Quick Open's AppKit field uses `Layout.quickOpenFieldFontSize`).
    static let popupField = FontToken(size: TypeRamp.field)
    /// The query field's magnifying glass (17, the field's size).
    static let popupFieldGlyph = FontToken(size: TypeRamp.field)
    /// A result row's title (13).
    static let popupRowTitle = FontToken(size: TypeRamp.body)
    /// A result row's folder, menu or Settings tab (11.5 secondary).
    static let popupRowDetail = FontToken(size: TypeRamp.hint)
    /// A result row's icon on its 24 pt plate (14).
    static let popupRowIcon = FontToken(size: TypeRamp.compactTitle)
    /// A Find in Files match line (SF Mono 12, spec §2).
    static let popupMatchLine = FontToken(size: TypeRamp.small, design: .monospaced)
    /// A search hit inside a match line (SF Mono 12 semibold, spec §9 "Search hit").
    static let popupMatchHit = FontToken(size: TypeRamp.small, weight: .semibold, design: .monospaced)
    /// The Find in Files preview header's file name (callout, medium).
    static let popupPreviewFileName = FontToken.style(.callout, weight: .medium)
    /// Search Everywhere's selected scope chip (12 semibold, round 3).
    static let popupScopeSelected = FontToken(size: TypeRamp.small, weight: .semibold)
    /// An unselected scope chip (12 regular).
    static let popupScope = FontToken(size: TypeRamp.small)
}
