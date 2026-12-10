import CoreKit
import EditorKit
import SwiftUI

/// The agent's text (CHATVIEW, design §5): the Markdown preview's blocks (code blocks get a Copy button), file mentions
/// as links that open Kite's editor, and thumbnails of the image files it names.
struct ChatAssistantTextRow: View {
    let markdown: ChatMarkdownSource
    let imageFiles: [URL]
    let id: ChatItem.ID
    let chat: ChatViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
            ForEach(Array(markdown.blocks.enumerated()), id: \.offset) { _, block in
                MarkdownBlockView(block: block, preview: markdown, codeFont: codeFont)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if !imageFiles.isEmpty {
                ChatThumbnailStrip(images: imageFiles.map(ChatImageKey.file), refs: [], chat: chat)
            }
        }
        .foregroundStyle(palette.label)
        .textSelection(.enabled)
        .environment(\.markdownCodeCopy, MarkdownCodeCopyAction { chat.copy($0) })
        .environment(\.openURL, OpenURLAction { url in
            chat.linkClicked(url, in: id)
            return .handled
        })
    }
}
