import CoreKit
import SwiftUI

/// A tool call (CHATVIEW, design §5): one line (chevron, symbol, name, summary, trailing status) that expands to its
/// details; the result's images (or the image file it wrote) show under the line either way. A summary that names a
/// file under the session's folder is a link to it.
struct ChatToolCallRow: View {
    let call: ChatToolCall
    let id: ChatItem.ID
    let chat: ChatViewModel
    let codeFont: Font

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale

    var body: some View {
        let expanded = chat.isExpanded(id)
        let presentation = ChatToolPresentation(call, workingFolder: chat.workingFolder)
        VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
            ChatToolCallLine(
                presentation: presentation, link: chat.toolLinks[id], isExpanded: expanded, codeFont: codeFont,
                toggle: { chat.toggleExpanded(id) }, open: { chat.openFile($0) }
            )
            Group {
                if expanded {
                    ChatToolCallDetail(
                        call: call, detail: chat.details[id], codeFont: codeFont, showAll: { chat.showFullResult(id) }
                    )
                }
                let images = ChatToolImages.keys(of: call, link: chat.toolLinks[id])
                if !images.isEmpty {
                    ChatThumbnailStrip(images: images, refs: call.images, chat: chat)
                }
            }
            .padding(.leading, scale.length(Layout.chatToolDetailIndent))
        }
    }
}
