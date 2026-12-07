import SwiftUI

/// The look of a `MenuBarItemButtonStyle` item: its hover (or keyboard focus) and pressed plates, and the focus
/// ring on the plate's edge. The ring lies inside the item, so neither the panel's edge nor the list cuts it.
struct MenuBarItemButtonBody<Label: View>: View {
    let label: Label
    let isPressed: Bool
    let isFocused: Bool
    @State private var isHovered = false
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        label
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .background {
                if let fill {
                    plate
                        .fill(palette.asset(fill))
                        .padding(.horizontal, scale.length(Layout.popupRowInset))
                }
            }
            .overlay {
                if isFocused, isEnabled {
                    plate
                        .strokeBorder(palette.accent, lineWidth: Layout.menuBarFocusRingWidth)
                        .padding(.horizontal, scale.length(Layout.popupRowInset))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
            .rechecksHover($isHovered)
            .onHover { hovering in
                withAnimation(Motion.hover(isHovering: hovering)) {
                    isHovered = hovering
                }
            }
    }

    private var plate: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
    }

    private var fill: ColorAssetName? {
        guard isEnabled else {
            return nil
        }
        if isPressed {
            return .pressedFill
        }
        return isHovered || isFocused ? .hoverFill : nil
    }
}
