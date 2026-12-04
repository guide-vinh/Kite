import Foundation

/// A strip's tab drags (DRAGTABS): the window's drag state and the workspace's begin and drop. Passed to the strips
/// explicitly (the main and bottom panes are hosted on their own, so an environment value would not reach both); `nil`
/// (a strip shown on its own, renders) leaves dragging out. `trace` notes each step in Debug builds (`TabDragTrace`).
struct TabStripDragHandler {
    let state: TabStripDragState
    let begin: @MainActor (TabStripDragState.Item) -> Void
    /// Drops the tab dragged at the drop into a slot of a strip when the payload names it.
    let drop: @MainActor (TabStripDragState.Item?, TabStripDragState.Strip, Int, String?) -> Void
    let trace: TabDragTrace

    @MainActor
    init(workspace: WorkspaceViewModel) {
        state = workspace.tabDrag
        let trace = TabDragTrace(subsystem: workspace.terminal.loggerSubsystem)
        self.trace = trace
        begin = { [weak workspace] item in
            trace.note("onDrag begin")
            workspace?.beginTabDrag(item)
        }
        drop = { [weak workspace] item, strip, slot, payload in
            trace.note(item == nil ? "reorder: no dragged tab" : "reorder", strip: strip, slot: slot)
            workspace?.dropDraggedTab(item, on: strip, atSlot: slot, payload: payload)
        }
    }
}
