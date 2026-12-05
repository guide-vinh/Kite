import Foundation
import Observation

/// One editor tab: a file and its own `EditorViewModel` (document, buffer and undo, notices, save, disk changes).
///
/// A preview tab (VS Code's italic tab) is replaced by the next file opened from a selection; it becomes permanent
/// (pinned) when its text is first edited, and stays pinned after undo. A tab restored at launch is not loaded until
/// it is first activated (`load()`). Closing the tab drops its `EditorViewModel`, which releases the buffer.
///
/// A diff tab (ADR 0039) has `diff` set: its `editor` never opens a document, so it stays in the state every path
/// already handles for a tab not loaded yet (not dirty, no document; events and disk checks do nothing). It is not the
/// tab of its file (`isShowing` is `false`), does not follow renames and is not remembered.
///
/// A terminal tab (TERMTAB) has `terminal` set, the same way: its `editor` never opens a document, it is no file's tab,
/// and the editor's record does not remember it (the terminal's own record does, `TerminalTabsViewModel+Restore`).
///
/// An image viewer tab (IMGLINK) has `imageViewer` set, the same way: the terminal's image viewer for an image path
/// clicked in an editor-area terminal (Tabs mode), with ← / → through the images that terminal printed. Not remembered.
@MainActor
@Observable
final class EditorTab: Identifiable {
    let id = UUID()
    /// The tab's file; follows renames of the file or a folder above it.
    private(set) var url: URL
    /// Whether this is the preview tab (at most one per window).
    private(set) var isPreview: Bool
    let editor: EditorViewModel
    /// The diff this tab shows; `nil` for a file tab.
    let diff: DiffTabViewModel?
    /// The terminal this tab shows (TERMTAB); `nil` for a file or diff tab.
    let terminal: TerminalTab?
    /// The terminal image viewer this tab shows (IMGLINK); `nil` for every other tab.
    let imageViewer: TerminalImageViewerViewModel?
    /// Whether Get Info applies to the tab's file (the result of loading it); `nil` until loaded.
    private(set) var showsInfo: Bool?
    /// The tab's Markdown preview while View > Markdown Preview is on for it (`EditorTabsViewModel+MarkdownPreview`).
    var markdownPreview: MarkdownPreviewViewModel?

    /// The tab became permanent because its text was edited (set by `EditorTabsViewModel` to persist the change).
    @ObservationIgnored var onPinnedByEdit: (@MainActor () -> Void)?
    @ObservationIgnored private var loadTask: Task<Bool, Never>?

    /// A tab for `url`. `showsInfo` is the result of a load already done by `editor`; `nil` for a tab that loads on
    /// first activation.
    init(
        url: URL,
        isPreview: Bool,
        editor: EditorViewModel,
        showsInfo: Bool? = nil,
        diff: DiffTabViewModel? = nil,
        terminal: TerminalTab? = nil,
        imageViewer: TerminalImageViewerViewModel? = nil
    ) {
        self.url = url
        self.isPreview = isPreview
        self.editor = editor
        self.diff = diff
        self.terminal = terminal
        self.imageViewer = imageViewer
        self.showsInfo = showsInfo
        if let showsInfo {
            loadTask = Task { showsInfo }
        }
        trackEdits()
    }

    /// The file name shown in the tab and the window title; a terminal tab's title (`TerminalTab.displayTitle`); an
    /// image viewer tab's shown image (a file's name, a Chat image's name), or the viewer's name while it shows a
    /// message without one.
    var fileName: String {
        if let imageViewer {
            return imageViewer.currentURL?.lastPathComponent ?? imageViewer.memoryImageName
                ?? TerminalImageViewerText.title()
        }
        return terminal?.displayTitle ?? url.lastPathComponent
    }

    /// The file the chip names: an image viewer tab's shown image, else `url`.
    var displayURL: URL {
        imageViewer?.currentURL ?? url
    }

    /// Whether the tab shows a file (not a diff, terminal or image viewer): remembered, listed in Recent Files,
    /// follows renames.
    var isFile: Bool {
        diff == nil && terminal == nil && imageViewer == nil
    }

    /// Whether the tab's file has unsaved changes.
    var isDirty: Bool {
        editor.isDirty
    }

    /// Whether the text was ever edited (also when undone since): such a tab is never replaced as a preview.
    var hasBeenEdited: Bool {
        (editor.document?.buffer.changeCount ?? 0) > 0
    }

    /// Whether `url` names this tab's file (standardized, so `a/./b` and `a/b` match).
    func isShowing(_ other: URL) -> Bool {
        isFile && url.standardizedFileURL == other.standardizedFileURL
    }

    /// Makes the tab permanent. Returns whether it was a preview tab.
    @discardableResult
    func pin() -> Bool {
        guard isPreview else {
            return false
        }
        isPreview = false
        return true
    }

    /// Loads the file on the first call; later calls wait for that load. Returns whether Get Info applies.
    @discardableResult
    func load() async -> Bool {
        if let diff {
            await diff.showed()
            let exists = await diff.fileExists()
            showsInfo = exists // A diff tab's Get Info applies while its file exists (a deleted file has none).
            return exists
        }
        if terminal != nil || imageViewer != nil {
            showsInfo = false // No Get Info: the terminal (or its image viewer) is not a file.
            return false
        }
        if let loadTask {
            return await loadTask.value
        }
        let task = Task { [editor, url] in
            await editor.open(url)
        }
        loadTask = task
        let result = await task.value
        showsInfo = result
        return result
    }

    /// Whether the file was loaded (or its load started).
    var isLoaded: Bool {
        loadTask != nil || diff != nil || terminal != nil || imageViewer != nil
    }

    /// `old` (the tab's file or a folder above it) was renamed to `new`: the tab and its document follow (buffer,
    /// undo and unsaved changes kept). Returns whether the tab moved.
    func moved(from old: URL, to new: URL) -> Bool {
        guard isFile, let movedURL = MovedURL.rebased(url, from: old, to: new) else {
            return false
        }
        url = movedURL
        editor.documentMoved(from: old, to: new)
        return true
    }

    /// Whether the tab's file is `item` or lies inside it.
    func isAtOrInside(_ item: URL) -> Bool {
        isFile && MovedURL.rebased(url, from: item, to: item) != nil
    }

    // MARK: Private

    /// Pins the preview tab on its first edit. Observation fires before the change, so the check runs one turn
    /// later on the main actor; tracking stops once the tab is permanent.
    private func trackEdits() {
        guard isPreview else {
            return
        }
        withObservationTracking {
            _ = editor.isDirty
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.editsChanged()
            }
        }
    }

    private func editsChanged() {
        if isPreview, editor.isDirty || hasBeenEdited {
            isPreview = false
            onPinnedByEdit?()
        }
        trackEdits()
    }
}
