import Foundation

/// One file to show in a project's workspace (`FileOpenRouter`), kept while that workspace does not exist yet.
/// `selects`: the file lies inside that project, so the tree / Changes selection moves to it as a tree click would.
/// `pane`: the editor pane it was dropped on; `nil`: the focused one.
struct FileOpenDelivery: Sendable, Equatable {
    let file: URL
    let selects: Bool
    var pane: EditorPane?
}
