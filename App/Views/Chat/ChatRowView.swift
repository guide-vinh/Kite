import CoreKit
import SwiftUI

/// One row of the Chat view (CHATVIEW, design §5): the view for its item's kind, padded to the list's gutters. Draws
/// from the view model only; every action goes back to it.
struct ChatRowView: View {
    let item: ChatItem
    let chat: ChatViewModel
    let codeFont: Font

    @Environment(\.uiScale) private var scale

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, scale.length(Layout.chatHorizontalPadding))
            .padding(.vertical, scale.length(Layout.chatRowVerticalPadding))
    }

    @ViewBuilder private var content: some View {
        switch item.kind {
        case let .userPrompt(text, images):
            ChatUserPromptRow(text: text, images: images, chat: chat)
        case .assistantText:
            if let markdown = chat.markdown(for: item) {
                ChatAssistantTextRow(
                    markdown: markdown, imageFiles: chat.linkedTexts[item.id]?.imageFiles ?? [],
                    id: item.id, chat: chat, codeFont: codeFont
                )
            }
        case let .thinking(characters, _):
            ChatThinkingRow(characters: characters)
        case let .toolCall(call):
            ChatToolCallRow(call: call, id: item.id, chat: chat, codeFont: codeFont)
        case let .compactBoundary(summary):
            ChatCompactionRow(summary: summary, isExpanded: chat.isExpanded(item.id)) {
                chat.toggleExpanded(item.id)
            }
        case let .systemNote(kind, text):
            ChatSystemNoteRow(kind: kind, text: text, codeFont: codeFont)
        case let .apiError(text):
            ChatNoticeRow(style: .apiError, text: text)
        case let .unsupported(type):
            ChatNoticeRow(style: .unsupported(type), text: nil)
        }
    }
}
