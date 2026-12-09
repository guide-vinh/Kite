import SwiftUI

/// The Find in Files popup's glob fields drawn on the card's own tokens, as Search Everywhere / Quick Open draw their
/// field on the card: the card background inside a rounded hairline border in the separator colour, no system bezel.
/// The system rounded-border style draws a control-background well, which in dark mode is a near-black block heavier
/// than the card. Placeholder and text keep the system field colours (placeholder and label), which read on the card in
/// both appearances.
struct FindPopupFieldStyle: ViewModifier {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, scale.length(Layout.findPopupFieldHorizontalPadding))
            .frame(height: scale.length(Layout.findPopupFieldHeight))
            .background(
                palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.findPopupFieldCornerRadius)
            )
            .overlay {
                RoundedRectangle(cornerRadius: Layout.findPopupFieldCornerRadius)
                    .strokeBorder(palette.separator, lineWidth: Layout.hairlineWidth)
            }
    }
}
