import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows (Show hidden files, Respect .gitignore, with a
/// footnote), where opened projects go (brief 42c), whether their terminal tabs are restored (FR-TERM-18) and whether
/// the rail shows the projects' own icons (ADR 2026-11-30 project-rail-shows-the-project-icon), whether
/// new tabs get shell integration (FR-TERM-19) and remember their commands (FR-TERM-20), the AI agents group (the
/// default agent and Custom command, the coordinator folder, session naming, ⌘V images, background notifications;
/// `AIAgentsSettingsSection`, steps 50 and 52), and
/// whether updates are checked automatically (step N1, `UpdatesSettingsSection`). (The preview tab option moved to
/// Settings > Editor in step 44.)
struct GeneralSettingsView: View {
    @Bindable var viewModel: GeneralSettingsViewModel
    @Environment(\.locale) private var locale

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
                SettingsRowDivider()
                restoresOutputRow
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.showsProjectIcons,
                    title: Text("settings.general.showsProjectIcons", tableName: "Settings"),
                    hint: Text("settings.general.showsProjectIcons.note", tableName: "Settings"),
                    control: .showsProjectIcons
                )
            }
            SettingsGroup(title: Text("settings.general.terminal", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: $viewModel.shellIntegration,
                    title: Text("settings.general.shellIntegration", tableName: "Settings"),
                    hint: shellIntegrationHint,
                    control: .shellIntegration
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $viewModel.commandHistory,
                    title: Text("settings.general.commandHistory", tableName: "Settings"),
                    hint: Text("settings.general.commandHistory.note", tableName: "Settings"),
                    control: .commandHistory
                )
            }
            AIAgentsSettingsSection(viewModel: viewModel)
            UpdatesSettingsSection()
        }
        .onAppear {
            viewModel.refresh()
        }
    }

    /// The Shell integration hint: the install's error while the switch is on and this run could not install it
    /// (S2), else the usual note.
    private var shellIntegrationHint: Text {
        guard viewModel.shellIntegration, let error = viewModel.shellIntegrationError else {
            return Text("settings.general.shellIntegration.note", tableName: "Settings")
        }
        let reason = error.message(locale: locale)
        return Text("settings.general.shellIntegration.unavailable \(reason)", tableName: "Settings")
    }

    /// Restore terminal output (FR-TERM-25), under Restore terminal tabs and disabled, shown off, while that is off
    /// (UX2-38); the footnote's number is `Limits.maxRestoredScrollbackLines`.
    private var restoresOutputRow: some View {
        let lines = viewModel.restoredOutputLineCount(locale: locale)
        return SettingsSwitchRow(
            isOn: $viewModel.showsTerminalOutputRestored,
            title: Text("settings.general.restoresTerminalOutput", tableName: "Settings"),
            hint: Text("settings.general.restoresTerminalOutput.note \(lines)", tableName: "Settings"),
            control: .restoresTerminalOutput
        )
        .disabled(!viewModel.restoresTerminalTabs)
    }

    private var openProjectsInRow: some View {
        let title = Text("settings.general.openProjectsIn", tableName: "Settings")
        return SettingsRow(title: title) {
            SettingsSegmentedControl(
                selection: $viewModel.projectOpenTarget,
                options: ProjectOpenTarget.allCases,
                title: { $0.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale) },
                label: title
            )
            .settingsControl(.projectOpenTarget)
        }
    }
}
