import SwiftUI

/// Drops on the rail's tile stack: only a dragged rail tile (`ProjectRailDragItem`) is accepted, i.e. a drop is valid
/// only while a rail drag is in flight (`draggedProject`); text or files from elsewhere do nothing. While it hovers,
/// the slot under the pointer (`ProjectRailDropTarget`, from the stack's row frames) shows the insertion line; a drop
/// moves the project there (the view model persists the order), sliding the tiles unless Reduce Motion is on.
struct ProjectRailDropDelegate: DropDelegate {
    let viewModel: ProjectRailViewModel
    /// The rows' frames in the stack's coordinates (the drop location's space).
    let rowFrames: [CGRect]
    @Binding var slot: Int?
    let reduceMotion: Bool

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

    func performDrop(info: DropInfo) -> Bool {
        let target = ProjectRailDropTarget.slot(forY: info.location.y, rowFrames: rowFrames)
        slot = nil
        var accepted = false
        withAnimation(Motion.railReorder(reduceMotion: reduceMotion)) {
            accepted = viewModel.dropDragged(atSlot: target)
        }
        return accepted
    }
}
