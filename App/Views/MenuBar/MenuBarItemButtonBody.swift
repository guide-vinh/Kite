import SwiftUI

/// The look of a `MenuBarItemButtonStyle` item: its hover (or keyboard focus) and pressed plates.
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
                    RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
                        .fill(palette.asset(fill))
                        .padding(.horizontal, scale.length(Layout.popupRowInset))
                }
            }
            .rechecksHover($isHovered)
            .onHover { hovering in
                withAnimation(Motion.hover(isHovering: hovering)) {
                    isHovered = hovering
                }
            }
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
