import EditorKit
import Foundation

/// A file tab the user closed, as Reopen Closed Tab brings it back (REOPENTAB): its file, its pane and place in that
/// pane's strip, where its editor was (caret, selection, scroll) and its own view choices. Never its text: the file
/// opens from the disk, so text the user chose not to save does not come back.
struct ClosedEditorTab: Equatable, Sendable {
    let url: URL
    let place: EditorStripPlace
    /// The editor's place; `nil` when the tab was never loaded (restored and not shown since).
    let viewState: EditorViewState?
    /// Its own soft wrap choice (`EditorViewModel.softWrapOverride`).
    let wrapsLines: Bool?
    let showsMarkdownPreview: Bool
}
