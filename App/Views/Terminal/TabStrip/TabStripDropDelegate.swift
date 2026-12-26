import SwiftUI

/// Drops on a tab strip (DRAGTABS): only a tab drag of this window that `strip` takes (`TabStripDragState.accepts`: a
/// terminal anywhere, a file or diff tab only in the editor strip). While it hovers, the slot under the pointer (from
/// the chips' frames, `TabStripDropTarget`) shows the insertion line; leaving the strip, Esc or a drop elsewhere takes
/// the line away and moves nothing. A drop loads the payload off the main actor and hands it to the workspace, which
/// moves the tab only when the payload names the dragged tab.
struct TabStripDropDelegate: DropDelegate {
    let strip: TabStripDragState.Strip
    let handler: TabStripDragHandler
    /// The strip's chip ids, in strip order.
    let order: [UUID]
    let reduceMotion: Bool

    func validateDrop(info: DropInfo) -> Bool {
        takes(info)
    }

    func dropEntered(info: DropInfo) {
        handler.trace.note(takes(info) ? "drop entered" : "drop entered, not taken", strip: strip)
        if takes(info) {
            showLine(at: info.location)
        }
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        guard takes(info) else {
            return DropProposal(operation: .forbidden)
        }
        showLine(at: info.location)
        return DropProposal(operation: .move)
    }

    func dropExited(info _: DropInfo) {
        if handler.state.target?.strip == strip {
            handler.state.target = nil
        }
    }

    func performDrop(info: DropInfo) -> Bool {
        let slot = slot(at: info.location)
        let item = handler.state.dragged // Captured now: the drag ends before the payload is loaded.
        handler.state.target = nil
        guard takes(info), let provider = info.itemProviders(for: [TabStripDragItem.type]).first else {
            handler.trace.note("performDrop refused", strip: strip, slot: slot)
            return false
        }
        handler.trace.note("performDrop", strip: strip, slot: slot)
        let handler = handler
        let strip = strip
        let animation = Motion.tabDrop(reduceMotion: reduceMotion)
        _ = provider.loadDataRepresentation(forTypeIdentifier: TabStripDragItem.type.identifier) { data, _ in
            // A load error leaves `data` nil: the workspace then treats the drop as foreign and ignores it.
            let payload = data.flatMap { String(bytes: $0, encoding: .utf8) }
            Task { @MainActor in
                withAnimation(animation) {
                    handler.drop(item, strip, slot, payload)
                }
            }
        }
        return true
    }

    /// A Kite tab drag in flight that this strip takes; never other data (no line for it).
    private func takes(_ info: DropInfo) -> Bool {
        handler.state.accepts(strip) && info.hasItemsConforming(to: [TabStripDragItem.type])
    }

    private func slot(at location: CGPoint) -> Int {
        TabStripDropTarget.slot(forX: location.x, chipFrames: handler.state.chipFrames(order, in: strip))
    }

    private func showLine(at location: CGPoint) {
        let target = TabStripDragState.Target(strip: strip, slot: slot(at: location))
        guard handler.state.target != target else {
            return
        }
        handler.trace.note("drop updated", strip: strip, slot: target.slot) // Once per slot change.
        withAnimation(Motion.tabDropLine(reduceMotion: reduceMotion)) {
            handler.state.target = target
        }
    }
}
