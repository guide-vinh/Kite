import SwiftUI

/// Settings > General, AI agents group (step 50 X3c; X3a and X3b's rows pushed Settings > Shell's last row 45 pt past
/// the window at Extra Large): the ⌘V pastes images into AI agents switch (step 50 A8), then the background
/// notification rows (`TerminalNotificationSettingsRows`, step 50 W4). It follows the AI Session group, which keeps
/// the command field (its title is the field's visible label). The view model comes from the environment (set by the
/// Settings scene); without one the group is not shown.
struct AIAgentsSettingsSection: View {
    @Environment(TerminalBehaviorSettingsViewModel.self) private var viewModel: TerminalBehaviorSettingsViewModel?

    var body: some View {
        if let viewModel {
            SettingsGroup(title: Text("settings.general.aiAgents", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).pastesImagesIntoAgents,
                    title: Text("settings.terminal.behavior.pasteImages", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.pasteImages.note", tableName: "Settings"),
                    control: .terminalPastesImagesIntoAgents
                )
                TerminalNotificationSettingsRows() // Step 50 W4.
            }
        }
    }
}
