import SwiftUI

/// The view-options button of the sidebar's top row (a glass `IconButtonStyle`: 15 pt `SecondaryLabel` glyph, 24 × 24;
/// the system tint does not colour the menu label): "Show Hidden Files" and "Respect .gitignore" for the file tree.
/// Shown on both sidebar tabs.
struct ViewOptionsMenu: View {
    let viewModel: FileTreeViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.palette) private var palette

    var body: some View {
        Menu {
            Toggle(isOn: showHiddenFiles) {
                Text("tree.option.showHidden", tableName: "Workspace")
            }
            Toggle(isOn: respectGitignore) {
                Text("tree.option.respectGitignore", tableName: "Workspace")
            }
            .disabled(!viewModel.isGitignoreAvailable)
        } label: {
            Image(systemName: SymbolName.viewOptions)
        }
        .menuStyle(.button)
        .buttonStyle(IconButtonStyle(surface: .glass))
        .menuIndicator(.hidden)
        .tint(palette.secondaryLabel)
        .frame(width: scale.length(Layout.iconButtonSize), height: scale.length(Layout.iconButtonSize))
        .accessibilityLabel(Text("tree.options", tableName: "Workspace"))
        .help(Text("tree.options", tableName: "Workspace"))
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
