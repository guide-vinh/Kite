import SwiftUI

/// The Floating Glass primary button (spec §9): `PrimaryButtonFill`, white 12.5 semibold title, the chip shadow;
/// pressed = `SelectionFill` without the shadow; disabled at 0.4. 28 pt tall with radius `Layout.Radius.chip` unless
/// given (the Welcome button: 36 pt, radius `Layout.Radius.group`).
struct PrimaryButtonStyle: ButtonStyle {
    var height: ScalableLength = Layout.emptyStateButtonHeight
    var cornerRadius: CGFloat = Layout.Radius.chip
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .uiFont(Typography.primaryButton)
            .foregroundStyle(palette.onSelection)
            .padding(.horizontal, scale.length(Layout.emptyStateButtonPadding))
            .frame(height: scale.length(height))
            .background {
                shape
                    .fill(configuration.isPressed ? palette.selectionFill : palette.primaryButtonFill)
                    .shadow(
                        color: configuration.isPressed ? palette.clear : palette.chipShadow,
                        radius: Elevation.chip.layerRadius,
                        y: Elevation.chip.offsetY
                    )
            }
            .contentShape(shape)
            .opacity(isEnabled ? Layout.fullOpacity : Layout.primaryButtonDisabledOpacity)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }
}
