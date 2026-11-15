import SwiftUI

/// Drops on the rail's tile stack: only a dragged rail tile (`ProjectRailDragItem`) is accepted, i.e. a drop is valid
/// only while a rail drag is in flight (`draggedProject`), and moves a tile only when the dropped text is that tile's
/// path key, so text or files from elsewhere do nothing, even after a rail drag ended off the rail. While it hovers,
/// the slot under the pointer (`ProjectRailDropTarget`, from the stack's row frames) shows the insertion line; a drop
/// moves the project there (the view model persists the order), sliding the tiles unless Reduce Motion is on.
struct ProjectRailDropDelegate: DropDelegate {
    let viewModel: ProjectRailViewModel
    /// The rows' frames in the stack's coordinates (the drop location's space).
    let rowFrames: [CGRect]
    @Binding var slot: Int?
    let reduceMotion: Bool
    /// The rail's slot for a slot between the stack's rows: the same slot, unless the overflowing rail shows the
    /// current tile out of rail order (`ProjectRailOverflow.railSlot`, review A m4).
    var railSlot: (Int) -> Int = { $0 }

    func validateDrop(info: DropInfo) -> Bool {
        viewModel.draggedProject != nil && info.hasItemsConforming(to: [ProjectRailDragItem.type])
    }

    func dropEntered(info: DropInfo) {
        slot = ProjectRailDropTarget.slot(forY: info.location.y, rowFrames: rowFrames)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        slot = ProjectRailDropTarget.slot(forY: info.location.y, rowFrames: rowFrames)
        return DropProposal(operation: .move)
    }

    func dropExited(info _: DropInfo) {
        slot = nil
    }

    /// Accepts the drop while a rail drag is in flight, then loads the item's text off the main actor and hands it to
    /// the view model, which moves the tile only if the text is the dragged tile's path key (brief 28b fix round 3).
    func performDrop(info: DropInfo) -> Bool {
        let target = railSlot(ProjectRailDropTarget.slot(forY: info.location.y, rowFrames: rowFrames))
        slot = nil
        guard viewModel.draggedProject != nil,
              let provider = info.itemProviders(for: [ProjectRailDragItem.type]).first
        else {
            viewModel.dropDragged(atSlot: target, payload: nil)
            return false
        }
        let viewModel = viewModel
        let animation = Motion.railReorder(reduceMotion: reduceMotion)
        _ = provider.loadDataRepresentation(forTypeIdentifier: ProjectRailDragItem.type.identifier) { data, _ in
            // A load error leaves `data` nil: the view model then treats the drop as foreign and ignores it.
            let payload = data.flatMap { String(bytes: $0, encoding: .utf8) }
            Task { @MainActor in
                withAnimation(animation) {
                    viewModel.dropDragged(atSlot: target, payload: payload)
                }
            }
        }
        return true
    }
}
