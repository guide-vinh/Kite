import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows (Show hidden files, Respect .gitignore, with a
/// footnote), where opened projects go (brief 42c), and the command New AI Session types. (The preview tab option
/// moved to Settings > Editor in step 44.)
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
                    title: Text("settings.general.showHidden", tableName: "Settings"),
                    control: .showHiddenFiles
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.respectGitignore,
                    title: Text("settings.general.respectGitignore", tableName: "Settings"),
                    control: .respectGitignore
                )
            }
            SettingsGroup(title: Text("settings.general.projects", tableName: "Settings")) {
                openProjectsInRow
            }
            SettingsGroup(
                title: Text("settings.general.aiSession", tableName: "Settings"),
                footnote: Text("settings.general.aiSession.note", tableName: "Settings")
            ) {
                AISessionCommandField(
                    text: $viewModel.aiSessionCommand,
                    errorMessage: viewModel.aiSessionCommandError
                )
            }
        }
        .onAppear {
            viewModel.refresh()
        }
    }

    private var openProjectsInRow: some View {
        let title = Text("settings.general.openProjectsIn", tableName: "Settings")
        return SettingsRow(title: title) {
            SettingsSegmentedControl(
                selection: $viewModel.projectOpenTarget,
                options: ProjectOpenTarget.allCases,
                title: { Text($0.titleKey, tableName: "Settings") },
                label: title
            )
            .settingsControl(.projectOpenTarget)
        }
    }
}
