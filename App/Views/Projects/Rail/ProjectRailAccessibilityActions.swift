import SwiftUI

/// A tile's VoiceOver custom actions, mirroring its context menu (project rail spec §5): Reveal in Finder, Close
/// Project, and Move Up / Move Down only where the project's group can move (no dead actions at the ends, none on a
/// worktree's child tile). A move announces the tile's new position ("Moved Kite to position 2").
struct ProjectRailAccessibilityActions: ViewModifier {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let url: URL
    /// The rail as drawn (`ProjectRailGroupMove.groups(of:)`).
    let groups: [[URL]]

    func body(content: Content) -> some View {
        content
            .accessibilityAction(named: Text("projectRail.menu.revealInFinder", tableName: Self.table)) {
                viewModel.revealInFinder(url)
            }
            .accessibilityAction(named: Text("projectRail.action.closeProject", tableName: Self.table)) {
                viewModel.closeProject(url)
            }
            .accessibilityActions {
                ForEach(viewModel.moveItems(for: url, in: groups).filter(\.isEnabled), id: \.direction) { move in
                    Button {
                        viewModel.accessibilityMove(url, by: move.direction.offset, in: groups)
                    } label: {
                        move.direction.title
                    }
                }
            }
    }
}
