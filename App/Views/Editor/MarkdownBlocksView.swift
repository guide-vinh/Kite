import EditorKit
import SwiftUI

/// The blocks of a container (a quote or a list item), stacked with the preview's block spacing.
struct MarkdownBlocksView: View {
    let blocks: [MarkdownBlock]
    let preview: MarkdownPreviewViewModel
    let codeFont: Font

    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.markdownListSpacing)) {
            ForEach(Array(blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(block: block, preview: preview, codeFont: codeFont)
            }
        }
    }
}
