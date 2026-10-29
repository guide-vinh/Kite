import SwiftUI

/// The row above the file tree: a menu with "Show hidden files" and "Respect .gitignore".
struct FileTreeOptionsBar: View {
    let viewModel: FileTreeViewModel

    var body: some View {
        HStack {
            Spacer()
            Menu {
                Toggle(isOn: showHiddenFiles) {
                    Text("tree.option.showHidden", tableName: "Workspace")
                }
                Toggle(isOn: respectGitignore) {
                    Text("tree.option.respectGitignore", tableName: "Workspace")
                }
                .disabled(!viewModel.isGitignoreAvailable)
            } label: {
                Label {
                    Text("tree.options", tableName: "Workspace")
                } icon: {
                    Image(systemName: SymbolName.viewOptions)
                }
                .labelStyle(.iconOnly)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .help(Text("tree.options", tableName: "Workspace"))
        }
        .padding(.horizontal, Layout.sidebarControlPadding)
        .padding(.vertical, Layout.treeRowSpacing)
    }

    private var showHiddenFiles: Binding<Bool> {
        Binding(
            get: { viewModel.showHiddenFiles },
            set: { value in Task { await viewModel.setShowHiddenFiles(value) } }
        )
    }

    private var respectGitignore: Binding<Bool> {
        Binding(
            get: { viewModel.respectGitignore },
            set: { value in Task { await viewModel.setRespectGitignore(value) } }
        )
    }
}
