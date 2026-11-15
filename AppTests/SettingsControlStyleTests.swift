import CoreGraphics
@testable import Kite
import Testing

/// Floating Glass Settings controls (piece D, spec §9): the switch, the segmented control and the theme swatches, as
/// colour rules, and their contrast in every theme × mode.
@MainActor
struct SettingsControlStyleTests {
    /// UX2-23: on is the accent; off is a neutral grey (`SecondaryLabel` at `switchOffTrackOpacity`), not the
    /// blue-tinted `SelectionUnfocused` that made an off switch look half on. UX2-38: disabled never shows the accent.
    @Test func switchTrackIsAccentOnlyWhenOnAndEnabled() {
        #expect(SettingsControlStyle.switchTrack(isOn: true) == .accentColor)
        #expect(SettingsControlStyle.switchTrackOpacity(isOn: true) == Layout.fullOpacity)
        #expect(SettingsControlStyle.switchTrack(isOn: false) == .secondaryLabel)
        #expect(SettingsControlStyle.switchTrackOpacity(isOn: false) == Layout.switchOffTrackOpacity)
        for isOn in [false, true] {
            #expect(SettingsControlStyle.switchTrack(isOn: isOn, isEnabled: false) == .secondaryLabel)
            let opacity = SettingsControlStyle.switchTrackOpacity(isOn: isOn, isEnabled: false)
            #expect(opacity == Layout.switchOffTrackOpacity)
            #expect(SettingsControlStyle.switchTrack(isOn: isOn) != .selectionUnfocused)
        }
    }

    /// Review B-m6: a disabled switch shows off (knob on the off side) whatever is stored; its track keeps the off
    /// track's strength (not dimmed a second time), and only the knob dims. A disabled system control dims too.
    @Test func aDisabledSwitchShowsOffWithAVisibleTrack() {
        #expect(SettingsControlStyle.switchShowsOn(isOn: true, isEnabled: true))
        #expect(!SettingsControlStyle.switchShowsOn(isOn: true, isEnabled: false))
        #expect(!SettingsControlStyle.switchShowsOn(isOn: false, isEnabled: false))
        #expect(SettingsControlStyle.switchTrackOpacity(isOn: true, isEnabled: false) == Layout.switchOffTrackOpacity)
        #expect(SettingsControlStyle.switchKnobOpacity(isEnabled: true) == Layout.fullOpacity)
        #expect(SettingsControlStyle.switchKnobOpacity(isEnabled: false) < Layout.fullOpacity)
        #expect(SettingsControlStyle.systemControlOpacity(isEnabled: false) < Layout.fullOpacity)
        #expect(SettingsControlStyle.systemControlOpacity(isEnabled: true) == Layout.fullOpacity)
    }

    /// The off track is neutral: in every theme and mode it is far less saturated than the accent (the theme's grey,
    /// not a tint of the on colour), and it is visible on the group box.
    @Test(arguments: ContrastScope.all)
    func offTrackIsNeutralAndVisible(scope: ContrastScope) throws {
        let card = try UIContrastBackdrops.asset(.cardBackground, scope)
        var secondary = try UIContrastBackdrops.asset(.secondaryLabel, scope)
        secondary.alpha *= Layout.switchOffTrackOpacity
        let off = WCAGContrast.composite(secondary, over: card)
        let accent = try UIContrastBackdrops.asset(.accentColor, scope)
        #expect(spread(off) < spread(accent) / 2, "\(scope) off track \(off) is grey next to the accent \(accent)")
        #expect(WCAGContrast.ratio(off, card) > 1.25, "\(scope) off track on the box: \(WCAGContrast.ratio(off, card))")
    }

    private func spread(_ color: RGBA) -> Double {
        max(color.red, color.green, color.blue) - min(color.red, color.green, color.blue)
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
