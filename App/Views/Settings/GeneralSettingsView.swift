import SwiftUI

/// Settings > General: the file tree defaults for newly opened windows (Show hidden files, Respect .gitignore, with a
/// footnote), where opened projects go (brief 42c) and whether their terminal tabs are restored (FR-TERM-18), whether
/// new tabs get shell integration (FR-TERM-19) and remember their commands (FR-TERM-20), the agent New AI Session
/// starts by default and the Custom command (step 50 A2), the AI agents group (⌘V images, background notifications;
/// `AIAgentsSettingsSection`, step 50 X3c), and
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
            }
            SettingsGroup(title: Text("settings.general.terminal", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: $viewModel.shellIntegration,
                    title: Text("settings.general.shellIntegration", tableName: "Settings"),
                    hint: shellIntegrationHint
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
                defaultAgentRow
                if viewModel.showsCustomCommand { // Only Custom runs this command (step 50 follow-up f1).
                    SettingsRowDivider()
                    AISessionCommandField(
                        text: $viewModel.aiSessionCommand,
                        errorMessage: viewModel.aiSessionCommandError
                    )
                }
            }
            AIAgentsSettingsSection()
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
        return Text("settings.general.shellIntegration.unavailable \(error)", tableName: "Settings")
    }

    /// Restore terminal output (FR-TERM-25), under Restore terminal tabs and disabled, shown off, while that is off
    /// (UX2-38); the footnote's number is `Limits.maxRestoredScrollbackLines`.
    private var restoresOutputRow: some View {
        let lines = viewModel.restoredOutputLineCount(locale: locale)
        return SettingsSwitchRow(
            isOn: $viewModel.showsTerminalOutputRestored,
            title: Text("settings.general.restoresTerminalOutput", tableName: "Settings"),
            hint: Text("settings.general.restoresTerminalOutput.note \(lines)", tableName: "Settings")
        )
        .disabled(!viewModel.restoresTerminalTabs)
    }

    /// The agent the sparkle starts until one is picked from its menu (step 50 A2): Claude Code, Codex or Custom (the
    /// command in the field below, shown only while Custom is the default).
    private var defaultAgentRow: some View {
        let title = Text("settings.general.aiSession.defaultAgent", tableName: "Settings")
        let bundle = LocalizedBundle.bundle(for: locale)
        return SettingsRow(title: title) {
            SettingsSegmentedControl(
                selection: $viewModel.defaultAgent,
                options: AIAgentChoice.allCases,
                title: { Text(verbatim: $0.title(bundle: bundle, locale: locale)) },
                label: title
            )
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
