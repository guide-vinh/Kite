import SwiftUI

/// The sidebar on the shell's glass, from the window's top edge: the top row (traffic lights, project name,
/// view options), then a segmented control switching between the file tree ("Files"), the git panel
/// ("Changes (n)") and Find in Files (the magnifying glass).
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
                    viewModel: viewModel.tree, selection: selection, icons: viewModel.icons, actions: viewModel.actions
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .changes:
                GitPanelView(
                    viewModel: viewModel.git, icons: viewModel.icons, actions: viewModel.actions, selection: selection
                ) { url in
                    viewModel.openPermanently(url)
                }
            case .search:
                FindInFilesView(viewModel: viewModel.findInFiles, icons: viewModel.icons)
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
