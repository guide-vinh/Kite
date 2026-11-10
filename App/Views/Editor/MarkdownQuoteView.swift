import EditorKit
import SwiftUI

/// A block quote: a bar on the leading side, the quoted blocks in the secondary label color.
struct MarkdownQuoteView: View {
    let blocks: [MarkdownBlock]
    let preview: MarkdownPreviewViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        HStack(alignment: .top, spacing: scale.length(Layout.markdownQuoteInset)) {
            Rectangle()
                .fill(palette.separator)
                .frame(width: Layout.markdownQuoteBarWidth)
            MarkdownBlocksView(blocks: blocks, preview: preview, codeFont: codeFont)
                .foregroundStyle(palette.secondaryLabel)
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
