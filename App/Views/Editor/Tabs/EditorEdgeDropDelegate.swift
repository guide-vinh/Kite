import SwiftUI

/// Drops on an edge of the editor area (SPLIT, ADR 2026-12-04 editor-split-panes): only a tab drag of this window
/// whose tab can split there (`TabStripDragHandler.canDropAtEdge`: not a lone tab). While it hovers, the half (or pane)
/// it would open is highlighted (`TabStripDragState.edgeTarget`); leaving, Esc or a drop elsewhere takes the highlight
/// away. A drop loads the payload off the main actor and hands it to the workspace, which moves the tab only when the
/// payload names the dragged tab (as `TabStripDropDelegate`).
struct EditorEdgeDropDelegate: DropDelegate {
    let pane: EditorPane
    let handler: TabStripDragHandler
    let reduceMotion: Bool

    func validateDrop(info: DropInfo) -> Bool {
        takes(info)
    }

    func dropEntered(info: DropInfo) {
        handler.trace.note(takes(info) ? "edge entered" : "edge entered, not taken")
        if takes(info) {
            withAnimation(Motion.tabDropLine(reduceMotion: reduceMotion)) {
                handler.state.edgeTarget = pane
            }
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard takes(info) else {
            return DropProposal(operation: .forbidden)
        }
        if handler.state.edgeTarget != pane {
            handler.state.edgeTarget = pane
        }
        return DropProposal(operation: .move)
    }

    func dropExited(info _: DropInfo) {
        if handler.state.edgeTarget == pane {
            handler.state.edgeTarget = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        let item = handler.state.dragged // Captured now: the drag ends before the payload is loaded.
        handler.state.edgeTarget = nil
        guard takes(info), let provider = info.itemProviders(for: [TabStripDragItem.type]).first else {
            handler.trace.note("edge drop refused")
            return false
        }
        let handler = handler
        let pane = pane
        let animation = Motion.tabDrop(reduceMotion: reduceMotion)
        _ = provider.loadDataRepresentation(forTypeIdentifier: TabStripDragItem.type.identifier) { data, _ in
            // A load error leaves `data` nil: the workspace then treats the drop as foreign and ignores it.
            let payload = data.flatMap { String(bytes: $0, encoding: .utf8) }
            Task { @MainActor in
                withAnimation(animation) {
                    handler.dropAtEdge(item, pane, payload)
                }
            }
        }
        return true
    }

    /// A Kite tab drag in flight whose tab can split here; never other data.
    private func takes(_ info: DropInfo) -> Bool {
        guard let item = handler.state.dragged, info.hasItemsConforming(to: [TabStripDragItem.type]) else {
            return false
        }
        return handler.canDropAtEdge(item)
    }
}
