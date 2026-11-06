import SwiftUI

/// The Find in Files popup's text fields (the query and the two globs) drawn on the card's own tokens, as Search
/// Everywhere / Quick Open draw their field on the card: the card background inside a rounded hairline border in the
/// separator colour, no system bezel. The system rounded-border style draws a control-background well, which in dark
/// mode is a near-black block heavier than the card. Placeholder and text keep the system field colours (placeholder
/// and label), which read on the card in both appearances. The text is the body font at the UI text size; at Medium it
/// is the inherited field font, which is today's look.
struct FindPopupFieldStyle: ViewModifier {
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .transformEnvironment(\.font) { font in
                // At Medium the field keeps the font it inherits, as before the text size existed: an explicit
                // `Font.body` draws the glob text about a pixel higher (brief 28 round C, Medium pixel identity).
                if scale != .medium {
                    font = scale.font(Typography.body)
                }
            }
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

extension View {
    /// Find's query field: in the popup the plain 17 pt field of the card's query row (`PopupFieldRow`, spec §2), else
    /// the system rounded border (the sidebar).
    @ViewBuilder
    func findQueryFieldStyle(inPopup: Bool) -> some View {
        if inPopup {
            textFieldStyle(.plain).uiFont(Typography.popupField)
        } else {
            textFieldStyle(.roundedBorder)
        }
    }

    /// The popup's card-token field look (`FindPopupFieldStyle`) when `inPopup`, else the system rounded border (the
    /// sidebar, unchanged).
    @ViewBuilder
    func findFieldStyle(inPopup: Bool) -> some View {
        if inPopup {
            modifier(FindPopupFieldStyle())
        } else {
            textFieldStyle(.roundedBorder)
        }
    }
}
