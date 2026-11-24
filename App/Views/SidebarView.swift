import SwiftUI

/// The sidebar on the shell's glass, from the window's top edge: the header (the traffic lights' row, then the project
/// name over the branch line, and the view options), then the navigator switching between the file tree ("Files") and
/// the git panel ("Changes" with its count badge) and the project's tasks with the last run's problems ("Run", step
/// 47):
/// the three sidebar tool windows. Each gets its focus handle from
/// `ToolWindowsViewModel` (its key focuses it, Esc returns to the editor). Find in Files is a popup over the window
/// (`FindInFilesPopup`).
struct SidebarView: View {
    @Bindable var viewModel: WorkspaceViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 0) {
            SidebarHeaderView(
                projectName: viewModel.projectName, branchLine: viewModel.branchLine(locale: locale),
                branchPopup: viewModel.branchPopup, toggleBranches: viewModel.toggleBranches, tree: viewModel.tree
            )
            SidebarNavigatorView(selection: $viewModel.sidebarTab, changedFileCount: viewModel.git.changedFileCount)
                // At Extra Large and the narrowest sidebar the chips need more room: they must not widen the column.
                .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
            switch viewModel.sidebarTab {
            case .files:
                FileTreeView(
                    viewModel: viewModel.tree, selection: selection, actions: viewModel.actions,
                    focus: viewModel.toolWindows.focus(for: .files), statusLetters: viewModel.git.treeStatusLetters
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .changes:
                GitPanelView(
                    viewModel: viewModel.git, changes: viewModel.changes, sessionChanges: viewModel.sessionChanges,
                    commit: viewModel.commit,
                    actions: viewModel.actions,
                    selectedURL: viewModel.selection, activeDiff: viewModel.editorTabs.activeTab?.diff?.handle,
                    focus: viewModel.toolWindows.focus(for: .changes)
                )
            case .run:
                RunPanelView(viewModel: viewModel.run, focus: viewModel.toolWindows.focus(for: .run))
            case .sessions:
                SessionsBoardPanelView()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(edges: .top) // The top row sits in the title-bar area, level with the traffic lights.
        // No background: the window's one shell (`ShellGlassBackground`, `WorkspaceView`) shows through the sidebar's
        // clear pane (`WorkspaceColumnsView`).
    }

    private var selection: Binding<URL?> {
        Binding(
            get: { viewModel.selection },
            set: { viewModel.select($0) }
        )
    }
}
