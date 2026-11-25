import SwiftUI

/// The boxes of Send to Coordinator…'s sheet (G9): the card colour, clipped to its rounded shape, with a hairline edge,
/// readable in light and dark.
struct HubHandoffBox: ViewModifier {
    let palette: Palette

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.group)
        content
            .background(palette.cardBackground, in: shape)
            .clipShape(shape)
            .overlay {
                shape.strokeBorder(palette.separator, lineWidth: Layout.chipEdgeWidth)
            }
    }
}
