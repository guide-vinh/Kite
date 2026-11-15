import SwiftUI

/// Publishes `workspace` to the menu commands (`\.workspace`) from a leaf of its own, or nothing when `nil`: in a
/// window's stack of projects only the shown project publishes, and the leaf comes and goes without touching the
/// views it sits behind (UX1-01).
struct WorkspacePublisher: ViewModifier {
    let workspace: WorkspaceViewModel?

    func body(content: Content) -> some View {
        content.background {
            if let workspace {
                Color.clear.focusedSceneValue(\.workspace, workspace)
            }
        }
    }
}
