import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows (Show hidden files, Respect .gitignore, with a
/// footnote), where opened projects go (brief 42c) and whether their terminal tabs are restored (FR-TERM-18), whether
/// new tabs get shell integration (FR-TERM-19) and remember their commands (FR-TERM-20), the command New AI Session
/// types, and whether updates are checked automatically (step N1, `UpdatesSettingsSection`). (The preview tab option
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
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.restoresTerminalTabs,
                    title: Text("settings.general.restoresTerminalTabs", tableName: "Settings"),
                    hint: Text("settings.general.restoresTerminalTabs.note", tableName: "Settings"),
                    control: .restoresTerminalTabs
                )
            }
            SettingsGroup(title: Text("settings.general.terminal", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: $viewModel.shellIntegration,
                    title: Text("settings.general.shellIntegration", tableName: "Settings"),
                    hint: Text("settings.general.shellIntegration.note", tableName: "Settings")
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.commandHistory,
                    title: Text("settings.general.commandHistory", tableName: "Settings"),
                    hint: Text("settings.general.commandHistory.note", tableName: "Settings")
                )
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
            UpdatesSettingsSection()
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
