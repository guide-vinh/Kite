import SwiftUI

/// Floating Glass type for the popup cards (`docs/design/floating-glass/spec.md` §6, §2 "Popups"; piece E3).
extension Typography {
    /// The query field's text in Find in Files (17; Quick Open's AppKit field uses `Layout.quickOpenFieldFontSize`).
    static let popupField = Font.system(size: TypeRamp.field)
    /// The query field's magnifying glass (17, the field's size).
    static let popupFieldGlyph = Font.system(size: TypeRamp.field)
    /// A result row's title (13).
    static let popupRowTitle = Font.system(size: TypeRamp.body)
    /// A result row's folder, menu or Settings tab (11.5 secondary).
    static let popupRowDetail = Font.system(size: TypeRamp.hint)
    /// A result row's icon on its 24 pt plate (14).
    static let popupRowIcon = Font.system(size: TypeRamp.compactTitle)
    /// A Find in Files match line (SF Mono 12, spec §2).
    static let popupMatchLine = Font.system(size: TypeRamp.small, design: .monospaced)
    /// A search hit inside a match line (SF Mono 12 semibold, spec §9 "Search hit").
    static let popupMatchHit = Font.system(size: TypeRamp.small, weight: .semibold, design: .monospaced)
    /// Search Everywhere's selected scope chip (12 semibold, round 3).
    static let popupScopeSelected = Font.system(size: TypeRamp.small, weight: .semibold)
    /// An unselected scope chip (12 regular).
    static let popupScope = Font.system(size: TypeRamp.small)
}
