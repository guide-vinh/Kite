import SwiftUI

/// A Markdown tab with its preview on (FR-EDIT-35): the editor leading and the preview trailing, split evenly with a
/// hairline between them, when the main area gives each at least the minimum pane width (`MarkdownPreviewLayout`);
/// in a narrower area the preview alone.
struct MarkdownSplitView<Editor: View>: View {
    let preview: MarkdownPreviewViewModel
    @ViewBuilder let editor: () -> Editor

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        GeometryReader { geometry in
            switch MarkdownPreviewLayout(width: geometry.size.width, scale: scale) {
            case .sideBySide:
                HStack(spacing: 0) {
                    editor()
                        .frame(maxWidth: .infinity)
                    Rectangle()
                        .fill(palette.separator)
                        .frame(width: Layout.markdownHairline)
                    MarkdownPreviewView(preview: preview)
                        .frame(maxWidth: .infinity)
                }
            case .previewOnly:
                MarkdownPreviewView(preview: preview)
            }
        }
    }
}
