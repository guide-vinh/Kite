/// One entry of an `EditorTabContextMenu`.
struct EditorTabContextMenuItem: Equatable, Sendable, Identifiable {
    let action: EditorTabContextAction
    let isEnabled: Bool

    var id: EditorTabContextAction {
        action
    }
}
