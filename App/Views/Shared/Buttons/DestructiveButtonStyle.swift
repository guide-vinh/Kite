import SwiftUI

/// The destructive button of a confirmation card (git spec §5): `StatusConflictedBadge` fill, white 12.5 semibold; the
/// size of `PrimaryButtonStyle`. Never the default button: ↩ does not reach it.
struct DestructiveButtonStyle: ButtonStyle {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .uiFont(Typography.primaryButton)
            .foregroundStyle(palette.onSelection)
            .padding(.horizontal, scale.length(Layout.emptyStateButtonPadding))
            .frame(height: scale.length(Layout.emptyStateButtonHeight))
            .background {
                shape
                    .fill(palette.asset(.statusConflictedBadge))
                    .opacity(configuration.isPressed ? Layout.destructiveButtonPressedOpacity : Layout.fullOpacity)
                    .shadow(
                        color: configuration.isPressed ? palette.clear : palette.chipShadow,
                        radius: Elevation.chip.layerRadius,
                        y: Elevation.chip.offsetY
                    )
            }
            .contentShape(shape)
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous)
    }
}
