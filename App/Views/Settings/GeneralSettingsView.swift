import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows.
struct GeneralSettingsView: View {
    @Bindable var viewModel: GeneralSettingsViewModel
    @Environment(\.palette) private var palette

    var body: some View {
        SettingsPane {
            LabeledContent {
                VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                    Toggle(isOn: $viewModel.showHiddenFiles) {
                        Text("settings.general.showHidden", tableName: "Settings")
                    }
                    Toggle(isOn: $viewModel.respectGitignore) {
                        Text("settings.general.respectGitignore", tableName: "Settings")
                    }
                    Text("settings.general.fileTree.note", tableName: "Settings")
                        .font(Typography.callout)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text("settings.general.fileTree", tableName: "Settings")
            }
        }
        .onAppear {
            viewModel.refresh()
        }
    }
}
