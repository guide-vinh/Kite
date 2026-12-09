import SwiftUI

/// The Floating Glass primary button (spec §9): `PrimaryButtonFill`, white 12.5 semibold title, the chip shadow;
/// pressed = `SelectionFill` without the shadow; disabled = the neutral plate (`PrimaryButtonLook`, UX2-24). 28 pt
/// tall with radius `Layout.Radius.chip` unless given (the Welcome button: 36 pt, radius `Layout.Radius.group`).
struct PrimaryButtonStyle: ButtonStyle {
    var height: ScalableLength = Layout.emptyStateButtonHeight
    var cornerRadius: CGFloat = Layout.Radius.chip
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let look = PrimaryButtonLook(isEnabled: isEnabled, isPressed: configuration.isPressed)
        return configuration.label
            .uiFont(Typography.primaryButton)
            .foregroundStyle(look.usesDisabledText ? palette.disabledLabel : palette.onSelection)
            .padding(.horizontal, scale.length(Layout.emptyStateButtonPadding))
            .frame(height: scale.length(height))
            .background {
                shape
                    .fill(palette.asset(look.fill))
                    .overlay {
                        if let edge = look.edge {
                            shape.strokeBorder(palette.asset(edge), lineWidth: Layout.hairlineWidth)
                        }
                    }
                    .shadow(
                        color: look.castsShadow ? palette.chipShadow : palette.clear,
                        radius: Elevation.chip.layerRadius,
                        y: Elevation.chip.offsetY
                    )
            }
            .contentShape(shape)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }
}
