import EditorKit
import Foundation

/// View > Markdown Preview for the active tab (FR-EDIT-35): per tab, remembered with the tabs
/// (`EditorTabRecord.showsMarkdownPreview`). Only a tab showing a Markdown document can toggle it.
extension EditorTabsViewModel {
    /// Whether View > Markdown Preview applies: the active tab shows a Markdown document.
    var canToggleMarkdownPreview: Bool {
        guard let tab = activeTab, activeEditor?.document?.language == .markdown else {
            return false
        }
        return Self.namesMarkdown(tab.url)
    }

    /// Whether `url`'s file name is a Markdown name (`.md`, …). A Markdown document renamed to another language keeps
    /// its highlighting until reopened, but has no preview; a restored record for another name gets none either.
    static func namesMarkdown(_ url: URL) -> Bool {
        SyntaxLanguage.detect(fileName: url.lastPathComponent, firstLine: nil) == .markdown
    }

    /// Stops and drops the previews of `moved` tabs whose new name is not a Markdown name (no more parsing).
    func dropMarkdownPreviews(ofRenamed moved: [EditorTab]) {
        for tab in moved where tab.markdownPreview != nil && !Self.namesMarkdown(tab.url) {
            tab.markdownPreview?.stop()
            tab.markdownPreview = nil
        }
    }

    /// Whether the active Markdown tab shows its preview (the menu item's checkmark).
    var isMarkdownPreviewShown: Bool {
        canToggleMarkdownPreview && activeTab?.markdownPreview != nil
    }

    /// Turns the active tab's preview on or off and remembers the choice. Turning it off gives the editor keyboard
    /// focus (now, or once it is on screen again after a preview shown alone); turning it on leaves focus where it is
    /// (the editor beside the preview is the same editor, `MarkdownSplitView`).
    func toggleMarkdownPreviewOfActiveTab() {
        guard canToggleMarkdownPreview, let tab = activeTab else {
            return
        }
        if tab.markdownPreview == nil {
            showMarkdownPreview(in: tab)
        } else {
            tab.markdownPreview?.stop()
            tab.markdownPreview = nil
            focusActiveEditor()
        }
        persist()
    }

    /// Gives `tab` a preview following its editor; linked files open in this window.
    func showMarkdownPreview(in tab: EditorTab) {
        let preview = MarkdownPreviewViewModel(editor: tab.editor, project: project, services: previews)
        preview.onOpenFile = { [weak self] url in
            self?.onOpenLinkedFile?(url)
        }
        tab.markdownPreview = preview
    }
}
