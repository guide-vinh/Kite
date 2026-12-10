import EditorKit
import Foundation

/// The tab's soft wrap (View > Soft Wrap) and the save clean-ups (Settings > Editor).
extension EditorViewModel {
    /// Whether this tab soft-wraps: its own choice, else Settings > Editor > Soft wrap by default.
    var wrapsLines: Bool {
        softWrapOverride ?? appearance.editor.wrapsLinesByDefault
    }

    /// View > Soft Wrap: this tab wraps the other way from now on (also after the default changes).
    func toggleSoftWrap() {
        softWrapOverride = !wrapsLines
    }

    /// Before a save of `document`: the clean-ups that are on, as one undoable edit of the buffer, so the editor
    /// shows what is written. Never for a read-only document (it is not saved either). A Markdown document keeps its
    /// trailing whitespace: two spaces at the end of a line are a hard line break there.
    func cleanUpBeforeSaving(_ document: EditorDocument) {
        var options = appearance.editor.saveCleanup
        if document.language == .markdown {
            options.trimsTrailingWhitespace = false
        }
        guard !options.isEmpty, !document.isReadOnly else {
            return
        }
        if document.buffer.applySaveCleanup(options, lineEnding: document.format.lineEnding) {
            logger.debug("Cleaned up the text before saving")
        }
    }
}
