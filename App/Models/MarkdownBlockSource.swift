import EditorKit
import Foundation

/// What the Markdown block views draw from (FR-EDIT-35; CHATVIEW reuses them for the agent's text): each inline
/// text's parsed form and the images' states. The Markdown preview of an editor tab is one; a chat row is another.
@MainActor
protocol MarkdownBlockSource: AnyObject {
    /// The parsed inline text of `source`.
    func inlineText(_ source: String) -> AttributedString
    func state(of image: MarkdownImage) -> MarkdownImageState
    /// Decides and loads `image` the first time its view appears.
    func loadImage(_ image: MarkdownImage) async
}

extension MarkdownPreviewViewModel: MarkdownBlockSource {
    func inlineText(_ source: String) -> AttributedString {
        content.inlineText(source)
    }
}
