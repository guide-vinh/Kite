import SwiftUI

/// The chip itself: a view, so it can track hover.
struct SidebarNavigatorChipBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool

    @State private var isHovered = false
    @Environment(\.uiScale) private var scale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        configuration.label
            .padding(.horizontal, scale.length(Layout.navigatorChipHorizontalPadding))
            .frame(height: scale.length(Layout.navigatorChipHeight))
            .background {
                ChipPlate(
                    state: ChipState.resolve(
                        isSelected: isSelected, isHovered: isHovered, isPressed: configuration.isPressed
                    ),
                    isSelected: isSelected
                )
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
            .animation(Motion.chipPress(reduceMotion: reduceMotion), value: configuration.isPressed)
            .onHover { hovering in
                withAnimation(Motion.hover(isHovering: hovering)) {
                    isHovered = hovering
                }
            }
    }
}
