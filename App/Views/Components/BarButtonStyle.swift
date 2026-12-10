import SwiftUI

/// The button of a terminal bar (the exit bar's Restart, the Resume offer's Resume; G4 review): the raised chip plate
/// of the Floating Glass secondary button (`ChipPlate`, sunk while pressed) around a title in the bar's own text style
/// (`Typography.callout`), so the title grows with the text size like the message beside it. A system bordered button
/// at `.small` keeps an 11 pt title at every size. 22 pt tall (scaled), disabled at 0.45.
struct BarButtonStyle: ButtonStyle {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .uiFont(Typography.callout)
            .foregroundStyle(palette.label)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, scale.length(Layout.barButtonHorizontalPadding))
            .frame(height: scale.length(Layout.barButtonHeight))
            .background {
                ChipPlate(state: configuration.isPressed ? .pressed : .selected, isSelected: false)
            }
            .contentShape(RoundedRectangle(cornerRadius: Layout.Radius.chip, style: .continuous))
            .opacity(isEnabled ? Layout.fullOpacity : Layout.secondaryButtonDisabledOpacity)
    }
}
