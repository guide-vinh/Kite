import SwiftUI

/// The accent insertion line where a dragged tab would drop (DRAGTABS): `Layout.tabStripInsertionLineWidth` wide and
/// `height` (the strip's chip height) tall.
struct TabStripInsertionLine: View {
    let height: CGFloat
    @Environment(\.palette) private var palette

    var body: some View {
        RoundedRectangle(cornerRadius: Layout.tabStripInsertionLineRadius)
            .fill(palette.accent)
            .frame(width: Layout.tabStripInsertionLineWidth, height: height)
            .accessibilityHidden(true)
    }
}
