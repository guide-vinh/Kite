import SwiftUI

/// The Settings window's tabs as Floating Glass chips (spec §2, handoff item 12): 76 × 44 pt, an 18 pt glyph over an
/// 11 pt label, centred in the 52 pt title area on the shell beside the traffic lights. The selected tab is a raised
/// chip (`SettingsTabStyle`); hover `HoverFill`; pressed sinks.
struct SettingsTabBar: View {
    @Binding var selection: SettingsTab

    var body: some View {
        HStack(spacing: Layout.settingsTabSpacing) {
            ForEach(SettingsTab.allCases, id: \.self) { tab in
                SettingsTabChip(tab: tab, isSelected: tab == selection) {
                    selection = tab
                }
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Layout.settingsTabBarHeight)
    }
}

/// One Settings tab chip; it tracks its own hover and press.
private struct SettingsTabChip: View {
    let tab: SettingsTab
    let isSelected: Bool
    let select: () -> Void
    @State private var isHovered = false
    @State private var isPressed = false
    @Environment(\.palette) private var palette

    var body: some View {
        let style = SettingsTabStyle(isSelected: isSelected)
        VStack(spacing: Layout.settingsTabInnerSpacing) {
            Image(systemName: tab.symbolName)
                .font(Typography.settingsTabGlyph)
                .foregroundStyle(palette.asset(style.glyph))
                .dimmedWhenInactive(.chromeGlyph)
                .frame(height: Layout.settingsTabGlyphBoxHeight)
                .accessibilityHidden(true)
            Text(tab.titleKey, tableName: "Settings")
                .font(Typography.settingsTabLabel(selected: isSelected))
                .foregroundStyle(palette.asset(style.foreground))
                .lineLimit(1)
                .minimumScaleFactor(Layout.themeSwatchNameMinimumScale)
        }
        .frame(width: Layout.settingsTabWidth, height: Layout.settingsTabHeight)
        .background {
            ChipPlate(state: style.chipState(isHovered: isHovered, isPressed: isPressed), isSelected: isSelected)
        }
        .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
        .onTapGesture(perform: select)
        .chipPressTracking($isPressed)
        .onHover { hovering in
            withAnimation(Motion.hover(isHovering: hovering)) {
                isHovered = hovering
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction(.default, select)
    }
}
