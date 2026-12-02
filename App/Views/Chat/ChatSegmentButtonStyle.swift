import SwiftUI

/// One segment of A's "Terminal | Chat" control (CHATVIEW): a symbol and a title on the icon buttons' plates
/// (`IconButtonState`: none at rest, the hover and pressed fills, `AccentSoft` with `AccentText` while selected), as
/// tall as an icon button and as wide as its label.
struct ChatSegmentButtonStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        ChatSegmentBody(configuration: configuration, isSelected: isSelected)
    }
}

/// The body of `ChatSegmentButtonStyle`: it tracks hover.
private struct ChatSegmentBody: View {
    let configuration: ButtonStyleConfiguration
    let isSelected: Bool
    @State private var isHovered = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let state = IconButtonState.resolve(
            isOn: isSelected, isHovered: isHovered && isEnabled, isPressed: configuration.isPressed
        )
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.iconButton, style: .continuous)
        configuration.label
            .uiFont(Typography.chatSegment)
            .foregroundStyle(palette.asset(state.glyph))
            .dimmedWhenInactive(.chromeGlyph)
            .padding(.horizontal, scale.length(Layout.chatToggleSegmentPadding))
            .frame(height: scale.length(Layout.iconButtonSize))
            .background {
                if let fill = state.fill(on: .panel) {
                    shape.fill(palette.asset(fill))
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? Layout.fullOpacity : Layout.iconButtonDisabledOpacity)
            .onHover { isHovered = $0 }
            .animation(Motion.hover(isHovering: isHovered), value: isHovered)
    }
}
