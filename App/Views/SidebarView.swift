import SwiftUI

/// The sidebar on the sidebar material, from the window's top edge: the top row (traffic lights, project name,
/// view options), then a segmented control switching between the file tree ("Files"), the git panel
/// ("Changes (n)") and Find in Files (the magnifying glass): the three sidebar tool windows. Each gets its focus
/// handle from `ToolWindowsViewModel` (its key focuses it, Esc returns to the editor).
struct SidebarView: View {
    @Bindable var viewModel: WorkspaceViewModel

    var body: some View {
        VStack(spacing: 0) {
            SidebarHeaderView(projectName: viewModel.projectName, tree: viewModel.tree)
            SidebarTabPicker(
                selection: $viewModel.sidebarTab,
                filesTitle: String(localized: "sidebar.tab.files", table: "Workspace"),
                changesTitle: viewModel.changesTabTitle
            )
            switch viewModel.sidebarTab {
            case .files:
                FileTreeView(
                    viewModel: viewModel.tree, selection: selection, icons: viewModel.icons, actions: viewModel.actions,
                    focus: viewModel.toolWindows.focus(for: .files)
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .changes:
                GitPanelView(
                    viewModel: viewModel.git, icons: viewModel.icons, actions: viewModel.actions, selection: selection,
                    focus: viewModel.toolWindows.focus(for: .changes)
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .search:
                FindInFilesView(
                    viewModel: viewModel.findInFiles, icons: viewModel.icons,
                    focus: viewModel.toolWindows.focus(for: .search)
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .ignoresSafeArea(edges: .top) // The top row sits in the title-bar area, level with the traffic lights.
        .background {
            SidebarBackground()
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
