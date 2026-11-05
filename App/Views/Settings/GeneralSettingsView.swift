import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows, and the editor's preview tab option.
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
                    .settingsControl(.showHiddenFiles)
                    Toggle(isOn: $viewModel.respectGitignore) {
                        Text("settings.general.respectGitignore", tableName: "Settings")
                    }
                    .settingsControl(.respectGitignore)
                    Text("settings.general.fileTree.note", tableName: "Settings")
                        .font(Typography.callout)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text("settings.general.fileTree", tableName: "Settings")
            }
            LabeledContent {
                VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                    Toggle(isOn: $viewModel.usesPreviewTab) {
                        Text("settings.general.usesPreviewTab", tableName: "Settings")
                    }
                    .settingsControl(.usesPreviewTab)
                    Text("settings.general.usesPreviewTab.note", tableName: "Settings")
                        .font(Typography.callout)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text("settings.general.editor", tableName: "Settings")
            }
        }
        .onAppear {
            viewModel.refresh()
        }
    }
}
