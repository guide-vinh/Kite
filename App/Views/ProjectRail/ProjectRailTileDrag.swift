import SwiftUI

/// A rail tile's drag source (`ProjectRailDropDelegate` takes the drop). G5-C variant B: a child tile is not a drag
/// source (it moves with its group, whose main repository's tile is), so it can never be dropped outside its group.
struct ProjectRailTileDrag: ViewModifier {
    let viewModel: ProjectRailViewModel
    let url: URL
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if isEnabled {
            content.onDrag {
                viewModel.beginDrag(url)
                return ProjectRailDragItem.provider(for: url)
            }
        } else {
            content
        }
    }
}
