import SwiftUI

/// The footer's recent projects menu: the recent projects that are not open (missing ones disabled), or "No Recent
/// Projects", then Clear Menu. The chosen project goes where "Open projects in" says (the current window by default,
/// or a new window).
struct ProjectRailRecentMenuItems: View {
    private static let table = "ProjectRail"

    let viewModel: ProjectRailViewModel
    let errors: WorkspaceErrorReporter?
    let presenter: ProjectWindowPresenter

    var body: some View {
        let recents = viewModel.recentProjects
        if recents.isEmpty {
            Text("projectRail.recent.empty", tableName: Self.table)
        }
        ForEach(recents) { item in
            Button(item.name) {
                Task {
                    await viewModel.openRecent(item, reportingTo: errors, presenter: presenter)
                }
            }
            .disabled(!item.isAvailable)
        }
        Divider()
        Button {
            viewModel.clearRecents()
        } label: {
            Text("projectRail.recent.clear", tableName: Self.table)
        }
        .disabled(!viewModel.canClearRecents)
    }
}
