import SwiftUI

/// A tile's context menu, step A subset (project rail spec §3): Switch to «name» (disabled for the current project),
/// Reveal in Finder, Copy Path, Color ▸ (`ProjectRailColorMenu`), Move Up / Move Down (disabled at the ends), Close
/// Project… (asks through the window's close guard), and Remove Worktree… for a linked worktree's project (G5).
struct ProjectRailContextMenu: View {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let item: ProjectRailItem
    let current: URL
    @Environment(\.worktreeActions) private var worktrees

    var body: some View {
        Button {
            viewModel.switchTo(item.url, from: current)
        } label: {
            Text(String(
                localized: "projectRail.menu.switchTo", defaultValue: "Switch to \(item.name)", table: Self.table
            ))
        }
        .disabled(item.url == current)
        Divider()
        Button {
            viewModel.revealInFinder(item.url)
        } label: {
            Text("projectRail.menu.revealInFinder", tableName: Self.table)
        }
        Button {
            viewModel.copyPath(item.url)
        } label: {
            Text("projectRail.menu.copyPath", tableName: Self.table)
        }
        ProjectRailColorMenu(viewModel: viewModel, url: item.url)
        Divider()
        Button {
            viewModel.moveUp(item.url)
        } label: {
            Text("projectRail.menu.moveUp", tableName: Self.table)
        }
        .disabled(!viewModel.canMoveUp(item.url))
        Button {
            viewModel.moveDown(item.url)
        } label: {
            Text("projectRail.menu.moveDown", tableName: Self.table)
        }
        .disabled(!viewModel.canMoveDown(item.url))
        Divider()
        Button {
            viewModel.closeProject(item.url)
        } label: {
            Text("projectRail.menu.closeProject", tableName: Self.table)
        }
        if let worktrees, worktrees.facts.fact(for: item.url)?.isLinked == true {
            Button {
                Task { await worktrees.remove(item.url, origin: current) }
            } label: {
                Text("projectRail.menu.removeWorktree", tableName: Self.table)
            }
            .disabled(worktrees.removalUnavailableReason(item.url) != nil)
        }
    }
}
