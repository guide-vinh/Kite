import Foundation

/// A strip's tab drags (DRAGTABS): the window's drag state and the workspace's begin and drop. Passed to the strips
/// explicitly (the main and bottom panes are hosted on their own, so an environment value would not reach both); `nil`
/// (a strip shown on its own, renders) leaves dragging out. `trace` notes each step in Debug builds (`TabDragTrace`).
struct TabStripDragHandler {
    let state: TabStripDragState
    /// Begins the drag of a chip's tab from its strip by a press (the mouse-down's timestamp); whether it began.
    let begin: @MainActor (TabStripDragState.Item, TabStripDragState.Strip, TimeInterval) -> Bool
    /// Drops the tab dragged at the drop into a slot of a strip when the payload names it.
    let drop: @MainActor (TabStripDragState.Item?, TabStripDragState.Strip, Int, String?) -> Void
    /// Whether the dragged tab can split the editor area at an edge (SPLIT).
    let canDropAtEdge: @MainActor (TabStripDragState.Item) -> Bool
    /// Drops the tab dragged at the drop on an edge of the editor area when the payload names it (SPLIT).
    let dropAtEdge: @MainActor (TabStripDragState.Item?, EditorPane, String?) -> Void
    let trace: TabDragTrace

    @MainActor
    init(workspace: WorkspaceViewModel) {
        state = workspace.tabDrag
        let trace = TabDragTrace(subsystem: TabDragTrace.appSubsystem)
        self.trace = trace
        begin = { [weak workspace] item, strip, press in
            let began = workspace?.beginTabDrag(item, from: strip, press: press) ?? false
            trace.note(began ? "onDrag begin" : "onDrag begin refused", strip: strip)
            return began
        }
        drop = { [weak workspace] item, strip, slot, payload in
            trace.note(item == nil ? "reorder: no dragged tab" : "reorder", strip: strip, slot: slot)
            workspace?.dropDraggedTab(item, on: strip, atSlot: slot, payload: payload)
        }
        canDropAtEdge = { [weak workspace] item in
            workspace?.canDropAtEditorEdge(item) ?? false
        }
        dropAtEdge = { [weak workspace] item, pane, payload in
            trace.note("edge drop")
            workspace?.dropDraggedTab(item, atEdge: pane, payload: payload)
        }
    }
}
