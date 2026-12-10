import SwiftUI

/// One row action (git spec §4): 20 × 20, radius 5, a 13 pt glyph; pressed = the `AccentSoft` plate. White on a focused
/// selection, like the rest of the row.
struct GitRowActionButtonStyle: ButtonStyle {
    let action: GitChangeRowAction
    /// A fixed pressed look (`\.changesRowPressedOverride`, snapshot evidence).
    var isForcedPressed = false
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette
    @Environment(\.backgroundProminence) private var backgroundProminence

    func makeBody(configuration: Configuration) -> some View {
        let size = scale.length(Layout.changeActionSize)
        configuration.label
            .uiFont(Typography.changeActionGlyph)
            .foregroundStyle(tint(isPressed: configuration.isPressed || isForcedPressed))
            .frame(width: size, height: size)
            .background {
                if configuration.isPressed || isForcedPressed {
                    shape.fill(palette.accentSoft)
                }
            }
            .contentShape(shape)
    }

    private func tint(isPressed: Bool) -> Color {
        if backgroundProminence == .increased, !isPressed {
            return palette.onSelection
        }
        return action.isAccented ? palette.asset(.accentColor) : palette.secondaryLabel
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Layout.Radius.crumb, style: .continuous)
    }
}
