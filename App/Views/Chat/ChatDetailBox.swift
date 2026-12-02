import SwiftUI

/// The card a tool row's input, result or diff sits in: the card colour with a hairline border.
struct ChatDetailBox: ViewModifier {
    @Environment(\.palette) private var palette

    func body(content: Content) -> some View {
        content
            .background(palette.cardBackground, in: RoundedRectangle(cornerRadius: Layout.chatDetailCornerRadius))
            .clipShape(RoundedRectangle(cornerRadius: Layout.chatDetailCornerRadius))
            .overlay(
                RoundedRectangle(cornerRadius: Layout.chatDetailCornerRadius)
                    .strokeBorder(palette.separator, lineWidth: Layout.chatHairline)
            )
    }
}
