import SwiftUI

/// The Floating Glass 24 × 24 icon button (spec §9): a 15 pt `SecondaryLabel` glyph on a radius 6 plate drawn as
/// `IconButtonState` says; disabled at 0.5; the glyph dims to 0.5 in an inactive window (`InactiveWindowDimming`).
struct IconButtonStyle: ButtonStyle {
    var surface: IconButtonSurface = .panel
    /// A toggled option that is on (`AccentSoft` plate, `AccentText` glyph).
    var isOn = false
    /// The plate's width; 24 pt by default (the agent menu's chevron is narrower, step 50 A2).
    var width: ScalableLength = Layout.iconButtonSize

    func makeBody(configuration: Configuration) -> some View {
        IconButtonBody(configuration: configuration, surface: surface, isOn: isOn, width: width)
    }
}

/// The body of `IconButtonStyle`: it tracks hover.
private struct IconButtonBody: View {
    let configuration: ButtonStyleConfiguration
    let surface: IconButtonSurface
    let isOn: Bool
    let width: ScalableLength
    @State private var isHovered = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        let state = IconButtonState.resolve(isOn: isOn, isHovered: isHovered, isPressed: configuration.isPressed)
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.iconButton, style: .continuous)
        configuration.label
            .uiFont(Typography.iconButtonGlyph)
            .foregroundStyle(palette.asset(state.glyph))
            .dimmedWhenInactive(.chromeGlyph)
            .frame(width: scale.length(width), height: scale.length(Layout.iconButtonSize))
            .background {
                if let fill = state.fill(on: surface) {
                    shape.fill(palette.asset(fill))
                }
            }
            .contentShape(shape)
            .opacity(isEnabled ? Layout.fullOpacity : Layout.iconButtonDisabledOpacity)
            .onHover { isHovered = $0 }
            .animation(Motion.hover(isHovering: isHovered), value: isHovered)
    }
}
