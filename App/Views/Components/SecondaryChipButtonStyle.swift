import SwiftUI

/// The Floating Glass secondary button (spec §9): a raised chip (`ChipState.selected`: `ChipFill`, `ChipHighlight`
/// edge, chip shadow) with a `Label` 12.5 medium title; pressed it sinks (`ChipState.pressed`); disabled at 0.45.
/// 28 pt tall, radius `Layout.Radius.chip`.
struct SecondaryChipButtonStyle: ButtonStyle {
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typography.secondaryButton)
            .foregroundStyle(palette.label)
            .padding(.horizontal, Layout.emptyStateButtonPadding)
            .frame(height: Layout.emptyStateButtonHeight)
            .background {
                ChipPlate(state: configuration.isPressed ? .pressed : .selected, isSelected: false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
            .opacity(isEnabled ? Layout.fullOpacity : Layout.secondaryButtonDisabledOpacity)
    }
}
