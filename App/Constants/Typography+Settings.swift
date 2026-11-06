import SwiftUI

/// Floating Glass type for the Settings window (`docs/design/floating-glass/spec.md` §6, §9).
extension Typography {
    /// A Settings tab's label: 11, semibold when selected.
    static func settingsTabLabel(selected: Bool) -> FontToken {
        FontToken(size: TypeRamp.secondary, weight: selected ? .semibold : .regular)
    }

    /// A Settings tab's glyph (18).
    static let settingsTabGlyph = FontToken.glyph(settingsTabGlyphSize)
    /// Point size of a Settings tab's glyph.
    static let settingsTabGlyphSize: ScalableLength = 18
    /// A group's title (11 semibold).
    static let settingsGroupTitle = FontToken(size: TypeRamp.secondary, weight: .semibold)
    /// A row's title (13).
    static let settingsRowTitle = FontToken(size: TypeRamp.body)
    /// A row's hint and a group's footnote (11).
    static let settingsHint = FontToken(size: TypeRamp.secondary)
    /// A segmented item: 11.5, semibold when selected.
    static func segmentedItem(selected: Bool) -> FontToken {
        FontToken(size: TypeRamp.hint, weight: selected ? .semibold : .regular)
    }

    /// A theme swatch's name: 12, semibold for the current theme.
    static func themeSwatchName(selected: Bool) -> FontToken {
        FontToken(size: TypeRamp.small, weight: selected ? .semibold : .regular)
    }
}
