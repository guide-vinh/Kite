import SwiftUI

/// The sidebar on the shell's glass, from the window's top edge: the header (the traffic lights' row, then the project
/// name over the branch line, and the view options), then the navigator switching between the file tree ("Files") and
/// the git panel ("Changes" with its count badge): the two sidebar tool windows. Each gets its focus handle from
/// `ToolWindowsViewModel` (its key focuses it, Esc returns to the editor). Find in Files is a popup over the window
/// (`FindInFilesPopup`).
struct SidebarView: View {
    @Bindable var viewModel: WorkspaceViewModel

    var body: some View {
        VStack(spacing: 0) {
            SidebarHeaderView(
                projectName: viewModel.projectName, branchLine: viewModel.branchLine, tree: viewModel.tree
            )
            SidebarNavigatorView(selection: $viewModel.sidebarTab, changedFileCount: viewModel.git.changedFileCount)
            switch viewModel.sidebarTab {
            case .files:
                FileTreeView(
                    viewModel: viewModel.tree, selection: selection, actions: viewModel.actions,
                    focus: viewModel.toolWindows.focus(for: .files)
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .changes:
                GitPanelView(
                    viewModel: viewModel.git, actions: viewModel.actions, selection: selection,
                    focus: viewModel.toolWindows.focus(for: .changes)
                ) { url in
                    viewModel.openPermanently(url)
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(edges: .top) // The top row sits in the title-bar area, level with the traffic lights.
        .background {
            // The same shell again, from the window's top edge so its glow lines up: `NavigationSplitView` draws its
            // own sidebar surface above anything behind the column, so the window-level shell cannot show through.
            ShellGlassBackground()
                .ignoresSafeArea()
        }
    }

    private var selection: Binding<URL?> {
        Binding(
            get: { viewModel.selection },
            set: { viewModel.select($0) }
        )
    }
}
