/// What an editor-area terminal tab's chip does (`EditorTerminalTabButton`), bound by the strip to the workspace.
struct EditorTerminalTabActions {
    let select: () -> Void
    let close: () -> Void
    let beginRename: () -> Void
    let commitRename: (String) -> Void
    let cancelRename: () -> Void
    let moveToPanel: () -> Void
    /// The menu's Split Right / Move to Other Pane item (SPLIT).
    var paneMove = EditorTabPaneMove(isSplit: false, isEnabled: false)
    var moveToOtherPane: () -> Void = {}
}
