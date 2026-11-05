import AppKit
@testable import Kite
import Testing

/// Round 3 item 1: Search Everywhere's scope chips use the Find option toggles' tokens — selected `AccentSoft` +
/// `AccentText`, unselected no plate + `SecondaryLabel` — and High Contrast keeps them because the pair reaches 7:1.
@MainActor
struct PopupScopeChipStyleTests {
    @Test func selectedScopeIsTheAccentChip() {
        #expect(PopupScopeChipStyle.state(isSelected: true) == .on)
        #expect(PopupScopeChipStyle.fill(isSelected: true) == .accentSoft)
        #expect(PopupScopeChipStyle.label(isSelected: true) == .accentText)
    }

    @Test func unselectedScopeHasNoPlateAndASecondaryLabel() {
        #expect(PopupScopeChipStyle.state(isSelected: false) == .rest)
        #expect(PopupScopeChipStyle.fill(isSelected: false) == nil)
        #expect(PopupScopeChipStyle.label(isSelected: false) == .secondaryLabel)
    }

    /// The Find option toggle's "on" state is the same as the selected scope (one language, one source).
    @Test func findOptionOnMatchesTheSelectedScope() {
        let on = PopupScopeChipStyle.state(isSelected: true)
        #expect(on.fill(on: .panel) == IconButtonState.on.fill(on: .panel))
        #expect(on.glyph == IconButtonState.on.glyph)
    }

    /// High Contrast keeps `AccentText` on `AccentSoft` (no `SelectionFill` fallback) because the resolved pair on the
    /// popup card reaches High Contrast's 7:1 text target in light and dark; every other theme reaches 4.5.
    @Test(arguments: ContrastScope.all)
    func selectedScopeLabelIsReadableOnTheCard(scope: ContrastScope) throws {
        let fill = try #require(PopupScopeChipStyle.fill(isSelected: true))
        let label = try UIContrastBackdrops.asset(PopupScopeChipStyle.label(isSelected: true), scope)
        let layers = try SearchContrastPairs.quickOpenCard(scope) + [UIContrastBackdrops.asset(fill, scope)]
        let ratio = WCAGContrast.ratio(foreground: label, layers: layers)
        let threshold = scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        #expect(ratio >= threshold, "\(scope): \(WCAGContrast.format(ratio))")
    }
}
