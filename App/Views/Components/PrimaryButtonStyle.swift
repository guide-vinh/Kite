import SwiftUI

/// The Floating Glass primary button (spec §9): `PrimaryButtonFill`, white 12.5 semibold title, the chip shadow;
/// pressed = `SelectionFill` without the shadow; disabled at 0.4. 28 pt tall, radius `Layout.Radius.chip`.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.primaryButton)
            .foregroundStyle(palette.onSelection)
            .padding(.horizontal, Layout.emptyStateButtonPadding)
            .frame(height: Layout.emptyStateButtonHeight)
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
        RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
    }
}
