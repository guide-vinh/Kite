import SwiftUI

/// A task row's Run button (step 47), the Changes row actions' look (`GitRowActionButtonStyle`): 20 × 20, radius 5, the
/// glyph in `AccentColor`, the `AccentSoft` plate while pressed; white on a focused selection, like the row's text.
struct RunRowButtonStyle: ButtonStyle {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.backgroundProminence) private var backgroundProminence
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let size = scale.length(Layout.runRowButtonSize)
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous)
        configuration.label
            .uiFont(Typography.changeActionGlyph)
            .foregroundStyle(tint(isPressed: configuration.isPressed))
            .frame(width: size, height: size)
            .background {
                if configuration.isPressed {
                    shape.fill(palette.accentSoft)
                }
            }
            .contentShape(shape)
    }

    private func tint(isPressed: Bool) -> Color {
        guard isEnabled else {
            return palette.disabledLabel
        }
        if backgroundProminence == .increased, !isPressed {
            return palette.onSelection
        }
        return palette.asset(.accentColor)
    }
}
