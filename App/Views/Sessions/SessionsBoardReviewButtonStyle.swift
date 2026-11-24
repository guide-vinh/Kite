import SwiftUI

/// A board row's Review button (G3): always visible (not a hover reveal), a small raised chip (`ChipPlate`, as the
/// secondary button's) with an 11 medium `Label` title; pressed it sinks; disabled at the secondary button's opacity.
struct SessionsBoardReviewButtonStyle: ButtonStyle {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .uiFont(Typography.sessionsBoardReview)
            .foregroundStyle(palette.label)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.sessionsBoardReviewPadding))
            .frame(height: scale.length(Layout.sessionsBoardReviewHeight))
            .background {
                ChipPlate(state: configuration.isPressed ? .pressed : .selected, isSelected: false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
            .opacity(isEnabled ? Layout.fullOpacity : Layout.secondaryButtonDisabledOpacity)
    }
}
