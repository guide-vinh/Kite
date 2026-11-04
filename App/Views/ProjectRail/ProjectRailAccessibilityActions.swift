import SwiftUI

/// A tile's VoiceOver custom actions, mirroring its context menu (project rail spec §5): Reveal in Finder, Close
/// Project, Move Up, Move Down (a move past either end does nothing).
struct ProjectRailAccessibilityActions: ViewModifier {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let url: URL

    func body(content: Content) -> some View {
        content
            .accessibilityAction(named: Text("projectRail.menu.revealInFinder", tableName: Self.table)) {
                viewModel.revealInFinder(url)
            }
            .accessibilityAction(named: Text("projectRail.action.closeProject", tableName: Self.table)) {
                viewModel.closeProject(url)
            }
            .accessibilityAction(named: Text("projectRail.menu.moveUp", tableName: Self.table)) {
                viewModel.moveUp(url)
            }
            .accessibilityAction(named: Text("projectRail.menu.moveDown", tableName: Self.table)) {
                viewModel.moveDown(url)
            }
    }
}
