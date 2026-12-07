import SwiftUI

/// Settings > General, AI agents group (one group since step 52; the AI Session group merged into it): the default
/// agent New AI Session starts (step 50 A2) and the Custom command (only while Custom is the default), the
/// coordinator's hub folder (`CoordinatorFolderSettingsRow`), whether Claude Code sessions are named after the project
/// (step 52) and whether agent sessions resume after an update (AUTORESUME), then the ⌘V pastes images into AI agents
/// switch (step 50 A8) and the background notification rows (`TerminalNotificationSettingsRows`, step 50 W4) and the
/// menu bar switches (`MenuBarSessionsSettingsRow`, step 51; `MenuBarUsageSettingsRow`), then the Chat view's layout
/// and Claude Code folder
/// (`ChatSettingsRows`, CHATVIEW). The paste, notification, menu bar and Chat rows' view models come from the
/// environment (set by the Settings scene); without them those rows are not shown.
struct AIAgentsSettingsSection: View {
    @Bindable var viewModel: GeneralSettingsViewModel
    @Environment(TerminalBehaviorSettingsViewModel.self) private var behavior: TerminalBehaviorSettingsViewModel?
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsGroup(
            title: Text("settings.general.aiAgents", tableName: "Settings"),
            footnote: Text("settings.general.aiSession.note", tableName: "Settings")
        ) {
            defaultAgentRow
            if viewModel.showsCustomCommand { // Only Custom runs this command (step 50 follow-up f1).
                SettingsRowDivider()
                AISessionCommandField(
                    text: $viewModel.aiSessionCommand,
                    error: viewModel.aiSessionCommandError
                )
            }
            SettingsRowDivider()
            CoordinatorFolderSettingsRow(viewModel: viewModel)
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $viewModel.namesClaudeSessions,
                title: Text("settings.general.aiAgents.namesSessions", tableName: "Settings"),
                hint: Text("settings.general.aiAgents.namesSessions.note", tableName: "Settings"),
                control: .namesClaudeSessions
            )
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $viewModel.resumesAgentsAfterUpdate,
                title: Text("settings.general.aiAgents.resumesAfterUpdate", tableName: "Settings"),
                hint: Text("settings.general.aiAgents.resumesAfterUpdate.note", tableName: "Settings"),
                control: .resumesAgentsAfterUpdate
            )
            if let behavior {
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(behavior).pastesImagesIntoAgents,
                    title: Text("settings.terminal.behavior.pasteImages", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.pasteImages.note", tableName: "Settings"),
                    control: .terminalPastesImagesIntoAgents
                )
            }
            TerminalNotificationSettingsRows() // Step 50 W4.
            MenuBarSessionsSettingsRow() // Step 51.
            MenuBarUsageSettingsRow()
            ChatSettingsRows() // CHATVIEW.
        }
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
            .settingsControl(.defaultAgent)
        }
    }
}
