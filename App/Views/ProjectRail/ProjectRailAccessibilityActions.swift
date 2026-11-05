import SwiftUI

/// A tile's VoiceOver custom actions, mirroring its context menu (project rail spec §5): Reveal in Finder, Close
/// Project, and Move Up / Move Down only where the project can move (no dead actions at the ends). A move announces
/// the project's new position ("Moved Kite to position 2").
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
            .accessibilityActions {
                if viewModel.canMoveUp(url) {
                    Button {
                        viewModel.accessibilityMove(url, by: -1)
                    } label: {
                        Text("projectRail.menu.moveUp", tableName: Self.table)
                    }
                }
                if viewModel.canMoveDown(url) {
                    Button {
                        viewModel.accessibilityMove(url, by: 1)
                    } label: {
                        Text("projectRail.menu.moveDown", tableName: Self.table)
                    }
                }
            }
    }
}
