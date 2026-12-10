import EditorKit
import Foundation

/// What the Markdown preview shows.
enum MarkdownPreviewContent: Equatable, Sendable {
    /// Before the first parse finished (or while the tab's file loads).
    case waiting
    /// The document's blocks and their parsed inline text (both made off the main actor).
    case blocks([MarkdownBlock], inline: MarkdownInlineTexts)
    /// The text is over `Limits.maxMarkdownPreviewSize`: a notice instead.
    case tooLarge

    /// `blocks` with their inline text parsed (off the main actor when called there).
    static func blocks(_ blocks: [MarkdownBlock]) -> Self {
        .blocks(blocks, inline: MarkdownInlineTexts(blocks))
    }

    /// The parsed inline text of `source` (`MarkdownInlineTexts`); its plain text outside `.blocks`.
    func inlineText(_ source: String) -> AttributedString {
        if case let .blocks(_, inline) = self {
            return inline.text(source)
        }
        return AttributedString(source)
    }
}
