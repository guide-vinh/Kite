/// One entry of a `FileContextMenu`.
struct FileContextMenuItem: Equatable, Sendable, Identifiable {
    let action: FileContextAction
    let isEnabled: Bool

    var id: FileContextAction {
        action
    }
}
