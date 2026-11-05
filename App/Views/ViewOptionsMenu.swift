import SwiftUI

/// The borderless view-options button of the sidebar's top row (a 15 pt `SecondaryLabel` glyph in a 24×24 frame; the
/// system tint no longer colours the menu label): "Show Hidden Files" and "Respect .gitignore" for the file tree.
/// Shown on both sidebar tabs.
struct ViewOptionsMenu: View {
    let viewModel: FileTreeViewModel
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
                .font(Typography.viewOptionsGlyph)
                .foregroundStyle(palette.secondaryLabel)
                .frame(width: Layout.viewOptionsButtonSize, height: Layout.viewOptionsButtonSize)
                .contentShape(Rectangle())
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .menuIndicator(.hidden)
        .tint(palette.secondaryLabel)
        .frame(width: Layout.viewOptionsButtonSize, height: Layout.viewOptionsButtonSize)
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
