import SwiftUI

/// The Settings window's tab bar (Fable review of piece A, M3): the native toolbar tabs drew the selected label
/// invisible, so the tabs are Kite's own buttons, centred on the Settings background: an 18 pt glyph over an 11 pt
/// label; the selected tab is `Label` on an `AccentSoft` plate (`SettingsTabStyle`). Piece D restyles them as chips.
struct SettingsTabBar: View {
    @Binding var selection: SettingsTab
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: Layout.settingsTabSpacing) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                tabButton(tab)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Layout.settingsTabBarHeight)
        .background(palette.asset(SettingsTabStyle.surface))
    }

    private func tabButton(_ tab: SettingsTab) -> some View {
        let style = SettingsTabStyle(isSelected: tab == selection)
        return Button {
            selection = tab
        } label: {
            VStack(spacing: Layout.settingsTabInnerSpacing) {
                Image(systemName: tab.symbolName)
                    .font(Typography.settingsTabGlyph)
                    .accessibilityHidden(true)
                Text(tab.titleKey, tableName: "Settings")
                    .font(Typography.settingsTabLabel(selected: style == .selected))
                    .lineLimit(1)
            }
            .foregroundStyle(palette.asset(style.foreground))
            .frame(width: Layout.settingsTabWidth, height: Layout.settingsTabHeight)
            .background {
                if let plate = style.plate {
                    RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
                        .fill(palette.asset(plate))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(style == .selected ? [.isButton, .isSelected] : .isButton)
    }
}
