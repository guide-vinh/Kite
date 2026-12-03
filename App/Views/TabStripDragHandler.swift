import Foundation

/// A strip's tab drags (DRAGTABS): the window's drag state and the workspace's begin and drop. Passed to the strips
/// explicitly (the main and bottom panes are hosted on their own, so an environment value would not reach both); `nil`
/// (a strip shown on its own, renders) leaves dragging out.
struct TabStripDragHandler {
    let state: TabStripDragState
    let begin: @MainActor (TabStripDragState.Item) -> Void
    /// Drops the tab dragged at the drop into a slot of a strip when the payload names it.
    let drop: @MainActor (TabStripDragState.Item?, TabStripDragState.Strip, Int, String?) -> Void

    @MainActor
    init(workspace: WorkspaceViewModel) {
        state = workspace.tabDrag
        begin = { [weak workspace] item in workspace?.beginTabDrag(item) }
        drop = { [weak workspace] item, strip, slot, payload in
            workspace?.dropDraggedTab(item, on: strip, atSlot: slot, payload: payload)
        }
    }
}
