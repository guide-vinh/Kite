import SwiftUI

/// The place in the editor area that takes what is being dragged: a tab at an edge (`EditorEdgeDropZones`), files over
/// a
/// pane (`EditorPaneFileDrop`).
struct EditorDropHighlight: View {
    @Environment(\.palette) private var palette

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        shape
            .fill(palette.accent.opacity(Layout.editorEdgeDropHighlightFillOpacity))
            .overlay(shape.strokeBorder(palette.accent, lineWidth: Layout.editorEdgeDropHighlightStroke))
            .padding(Layout.editorEdgeDropHighlightInset)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
