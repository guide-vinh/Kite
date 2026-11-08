import CoreGraphics
@testable import Kite
import Testing

/// Floating Glass Settings controls (piece D, spec §9): the switch, the segmented control and the theme swatches, as
/// colour rules, and their contrast in every theme × mode.
@MainActor
struct SettingsControlStyleTests {
    @Test func switchTrackIsAccentWhenOn() {
        #expect(SettingsControlStyle.switchTrack(isOn: true) == .accentColor)
        #expect(SettingsControlStyle.switchTrack(isOn: false) == .selectionUnfocused)
    }

    @Test func textFieldUsesTheSegmentedPlateAndLabelColors() {
        #expect(SettingsControlStyle.textFieldFill == SettingsControlStyle.segmentedTrack)
        #expect(SettingsControlStyle.textFieldEdge == SettingsControlStyle.segmentedTrackEdge)
        #expect(SettingsControlStyle.textFieldText == .label)
        #expect(SettingsControlStyle.textFieldPlaceholder == .secondaryLabel)
    }

    @Test func segmentedControlIsATrackWithAChip() {
        #expect(SettingsControlStyle.segmentedTrack == .tabStripBackground)
        #expect(SettingsControlStyle.segmentedTrackEdge == .separator)
        #expect(SettingsControlStyle.segmentedItem(isSelected: true) == .label)
        #expect(SettingsControlStyle.segmentedItem(isSelected: false) == .secondaryLabel)
        #expect(Layout.segmentedTrackHeight.base - 2 * Layout.segmentedTrackInset.base > 0)
    }

    @Test func currentSwatchHasTheAccentRing() {
        #expect(SettingsControlStyle.swatchRing == .accentColor)
        #expect(SettingsControlStyle.swatchName(isSelected: true) == .label)
        #expect(SettingsControlStyle.swatchName(isSelected: false) == .secondaryLabel)
        #expect(Layout.themeSwatchHeight.base == 52)
        #expect(Limits.themeGridColumns == ThemeID.allCases.count)
    }

    /// The six swatches and their gaps fit the Appearance box inside the 680 pt window.
    @Test func swatchRowFitsTheWindow() {
        let card = Layout.themeSwatchWidth.base + 2 * Layout.themeSelectionRingGap
        let count = CGFloat(Limits.themeGridColumns)
        let row = count * card + (count - 1) * Layout.themeCardSpacing.base
        let box = Layout.settingsWindowWidth.base - 2 * Layout.panelGutter - 2 * Layout.settingsBodyHorizontalPadding
            .base
        #expect(row + 2 * Layout.themeSwatchBoxPadding.base <= box)
    }

    /// Text on the controls: the segmented items on their track (over the group box) and the rows on the box.
    @Test(arguments: ContrastScope.all)
    func controlTextIsReadable(scope: ContrastScope) throws {
        let threshold = scope.theme == .highContrast ? WCAGContrast.highContrastText : WCAGContrast.text
        let card = try UIContrastBackdrops.asset(.cardBackground, scope)
        let secondary = try UIContrastBackdrops.asset(.secondaryLabel, scope)
        let label = try UIContrastBackdrops.asset(.label, scope)
        let track = try WCAGContrast.ratio(
            foreground: secondary, layers: [card, UIContrastBackdrops.asset(.tabStripBackground, scope)]
        )
        #expect(track >= threshold, "\(scope) Secondary on the track: \(track)")
        #expect(WCAGContrast.ratio(foreground: label, layers: [card]) >= threshold, "\(scope) Label on the box")
        #expect(WCAGContrast.ratio(foreground: secondary, layers: [card]) >= threshold, "\(scope) hint on the box")
    }
}
