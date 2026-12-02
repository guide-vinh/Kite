import EditorKit
import Foundation

/// An assistant text parsed for the Markdown block views (CHATVIEW reuses the preview's blocks): its blocks and their
/// inline texts, parsed once. Images written in Markdown (`![…](…)`) are not loaded in the chat; they show their alt
/// text with the "image not loaded" mark (file mentions show thumbnails through the row's links instead).
@MainActor
final class ChatMarkdownSource: MarkdownBlockSource {
    let text: String
    let blocks: [MarkdownBlock]
    private let inline: MarkdownInlineTexts

    init(text: String) {
        self.text = text
        blocks = MarkdownBlockParser.parse(text)
        inline = MarkdownInlineTexts(blocks)
    }

    func inlineText(_ source: String) -> AttributedString {
        inline.text(source)
    }

    func state(of _: MarkdownImage) -> MarkdownImageState {
        .notLoaded(.unreadable)
    }

    func loadImage(_: MarkdownImage) async {}
}
