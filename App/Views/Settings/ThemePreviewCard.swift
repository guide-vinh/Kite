import SwiftUI

/// One theme in the Settings theme grid: its window thumbnail and its localized name. The selected card has an accent
/// ring around the thumbnail and a check mark; VoiceOver reads "<name>, theme" and the selected trait.
struct ThemePreviewCard: View {
    let theme: ThemeID
    let isSelected: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(spacing: Layout.themeCardCaptionSpacing) {
            ThemeThumbnailView(theme: theme)
                .padding(Layout.themeSelectionRingGap)
                .overlay {
                    RoundedRectangle(cornerRadius: ringCornerRadius)
                        .strokeBorder(
                            isSelected ? palette.accent : palette.clear,
                            lineWidth: Layout.themeSelectionRingWidth
                        )
                }
                .overlay(alignment: .topTrailing) {
                    if isSelected {
                        checkmark
                    }
                }
            Text(theme.displayNameKey, tableName: ThemeID.nameTable)
                .font(Typography.callout)
                .fontWeight(isSelected ? .semibold : .regular)
                .foregroundStyle(palette.label)
                .lineLimit(1)
        }
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(
            "settings.appearance.theme.card \(Text(theme.displayNameKey, tableName: ThemeID.nameTable))",
            tableName: "Settings"
        ))
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    /// The ring follows the thumbnail's corners, offset by the gap between them.
    private var ringCornerRadius: CGFloat {
        Layout.themeThumbnailCornerRadius + Layout.themeSelectionRingGap
    }

    /// White check on the prominent fill (the pair the Welcome "Open Folder…" button already passes).
    private var checkmark: some View {
        Image(systemName: SymbolName.selectedTheme)
            .symbolRenderingMode(.palette)
            .foregroundStyle(palette.onSelection, palette.primaryButtonFill)
            .font(Typography.themeCheckmark)
            .background(Circle().fill(palette.onSelection).padding(Layout.themeSelectionRingGap))
            .offset(x: Layout.themeCheckmarkOffset, y: -Layout.themeCheckmarkOffset)
    }
}
