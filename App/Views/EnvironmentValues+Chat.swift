import SwiftUI

/// Copies a Markdown code block's text (CHATVIEW): set by the Chat view, so its code blocks get a Copy button.
struct MarkdownCodeCopyAction {
    let copy: @MainActor (String) -> Void

    @MainActor
    func callAsFunction(_ text: String) {
        copy(text)
    }
}

extension EnvironmentValues {
    /// `nil` in the editor's Markdown preview (no Copy button there).
    @Entry var markdownCodeCopy: MarkdownCodeCopyAction?
}
