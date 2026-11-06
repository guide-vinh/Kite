import SwiftUI

/// One theme in Settings > Appearance (Floating Glass spec §2): a 52 pt swatch (radius `Layout.Radius.group`) in the
/// theme's own colours for the current appearance (its `ShellGlow` sky, its accent square, a mini `ContentBackground`
/// panel with a `PanelStroke` edge) and its name under it. The current theme has a 2.5 pt `AccentColor` ring around
/// the swatch and a semibold `Label` name. VoiceOver reads "<name>, theme" and the selected trait.
struct ThemeSwatchView: View {
    let theme: ThemeID
    let isSelected: Bool
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    /// The theme's own colours (the swatch shows the theme, not the window's current one).
    private var swatchPalette: Palette {
        Palette(theme: theme)
    }

    var body: some View {
        VStack(spacing: scale.length(Layout.themeCardCaptionSpacing)) {
            swatch
                .padding(Layout.themeSelectionRingGap)
                .overlay {
                    if isSelected {
                        RoundedRectangle(cornerRadius: ringRadius, style: .continuous)
                            .strokeBorder(
                                palette.asset(SettingsControlStyle.swatchRing),
                                lineWidth: Layout.themeSelectionRingWidth
                            )
                    }
                }
            Text(theme.displayNameKey, tableName: ThemeID.nameTable)
                .uiFont(Typography.themeSwatchName(selected: isSelected))
                .foregroundStyle(palette.asset(SettingsControlStyle.swatchName(isSelected: isSelected)))
                .lineLimit(1)
                .minimumScaleFactor(Layout.themeSwatchNameMinimumScale)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(
            "settings.appearance.theme.card \(Text(theme.displayNameKey, tableName: ThemeID.nameTable))",
            tableName: "Settings"
        ))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    private var swatch: some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        let panel = RoundedRectangle(cornerRadius: Layout.Radius.row, style: .continuous)
        return swatchPalette.shellGlow
            .overlay(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: Layout.Radius.keyCap, style: .continuous)
                    .fill(swatchPalette.accent)
                    .frame(
                        width: scale.length(Layout.themeSwatchAccentSize),
                        height: scale.length(Layout.themeSwatchAccentSize)
                    )
                    .padding(scale.length(Layout.themeSwatchAccentInset))
            }
            .overlay(alignment: .topLeading) {
                panel
                    .fill(swatchPalette.contentBackground)
                    .overlay { panel.strokeBorder(swatchPalette.panelStroke, lineWidth: Layout.panelStrokeWidth) }
                    .padding(.leading, scale.length(Layout.themeSwatchPanelLeading))
                    .padding(.top, scale.length(Layout.themeSwatchPanelTop))
                    .offset(
                        x: scale.length(Layout.themeSwatchAccentInset),
                        y: scale.length(Layout.themeSwatchAccentInset)
                    )
            }
            .frame(width: scale.length(Layout.themeSwatchWidth), height: scale.length(Layout.themeSwatchHeight))
            .clipShape(shape)
            .overlay { shape.strokeBorder(swatchPalette.panelStroke, lineWidth: Layout.panelStrokeWidth) }
            .accessibilityHidden(true)
    }

    /// The ring follows the swatch's corners, offset by the gap between them.
    private var ringRadius: CGFloat {
        Layout.Radius.group + Layout.themeSelectionRingGap
    }
}
