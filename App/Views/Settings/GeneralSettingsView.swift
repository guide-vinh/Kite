import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows (Show hidden files, Respect .gitignore, with a
/// footnote), and the editor's preview tab option.
struct GeneralSettingsView: View {
    @Bindable var viewModel: GeneralSettingsViewModel

    var body: some View {
        SettingsPane {
            SettingsGroup(
                title: Text("settings.general.fileTree", tableName: "Settings"),
                footnote: Text("settings.general.fileTree.note", tableName: "Settings")
            ) {
                SettingsSwitchRow(
                    isOn: $viewModel.showHiddenFiles,
                    title: Text("settings.general.showHidden", tableName: "Settings")
                )
                .settingsControl(.showHiddenFiles)
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.respectGitignore,
                    title: Text("settings.general.respectGitignore", tableName: "Settings")
                )
                .settingsControl(.respectGitignore)
            }
            SettingsGroup(title: Text("settings.general.editor", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: $viewModel.usesPreviewTab,
                    title: Text("settings.general.usesPreviewTab", tableName: "Settings"),
                    hint: Text("settings.general.usesPreviewTab.note", tableName: "Settings")
                )
                .settingsControl(.usesPreviewTab)
            }
        }
        .onAppear {
            viewModel.refresh()
        }
    }
}
