import CoreKit
import SwiftUI

/// The user's prompt (CHATVIEW, design §9): a bubble on the trailing side that hugs a short prompt, its text and pasted
/// images left-aligned
/// inside it; a very long prompt is cut with a note (the terminal has all of it).
struct ChatUserPromptRow: View {
    let text: String
    let images: [ChatImageRef]
    let chat: ChatViewModel

    @Environment(\.palette) private var palette
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        let shown = ChatTextCap.characters(text, max: Limits.chatPromptCharacters)
        VStack(alignment: .leading, spacing: scale.length(Layout.chatRowSpacing)) {
            if !shown.text.isEmpty {
                Text(verbatim: shown.text)
                    .uiFont(Typography.chatBody)
                    .foregroundStyle(palette.label)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if shown.isCut {
                Text(verbatim: ChatText.promptCut(bundle: LocalizedBundle.bundle(for: locale), locale: locale))
                    .uiFont(Typography.chatSecondary)
                    .foregroundStyle(palette.secondaryLabel)
            }
            if !images.isEmpty {
                ChatThumbnailStrip(images: images.map(ChatImageKey.transcript), refs: images, chat: chat)
            }
        }
        .padding(scale.length(Layout.chatBubblePadding))
        .background(palette.accentSoft, in: RoundedRectangle(cornerRadius: Layout.chatBubbleCornerRadius))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.leading, scale.length(Layout.chatBubbleLeadingInset))
    }
}
