import SwiftUI

/// The sidebar: a segmented control switching between the file tree ("Files") and the git panel ("Changes").
struct SidebarView: View {
    @Bindable var viewModel: WorkspaceViewModel

    var body: some View {
        VStack(spacing: 0) {
            Picker(selection: $viewModel.sidebarTab) {
                Text("sidebar.tab.files", tableName: "Workspace").tag(SidebarTab.files)
                Text(verbatim: viewModel.changesTabTitle).tag(SidebarTab.changes)
            } label: {
                Text("sidebar.tab.label", tableName: "Workspace")
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(Layout.sidebarControlPadding)
            Divider()
            switch viewModel.sidebarTab {
            case .files:
                FileTreeView(viewModel: viewModel.tree, selection: selection)
            case .changes:
                GitPanelView(viewModel: viewModel.git)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(nsColor: .windowBackgroundColor))
    }

    private var selection: Binding<URL?> {
        Binding(
            get: { viewModel.selection },
            set: { viewModel.select($0) }
        )
    }
}
