import SwiftUI

/// The accent plate that shows where files dragged over the tree would go: behind the target folder's row and the rows
/// inside it, or (`isWholeTree`) around the whole tree for the project folder.
struct TreeDropHighlight: View {
    var isWholeTree = false
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(
            cornerRadius: isWholeTree ? Layout.Radius.group : Layout.Radius.row, style: .continuous
        )
        shape
            .fill(palette.accent.opacity(isWholeTree ? Layout.treeDropAreaFillOpacity : Layout.treeDropRowFillOpacity))
            .overlay {
                if isWholeTree {
                    shape.strokeBorder(palette.accent, lineWidth: Layout.treeDropStroke)
                }
            }
            .padding(.horizontal, Layout.selectionHorizontalInset)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
