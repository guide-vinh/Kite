import SwiftUI

/// Settings → General, AI agents group, last row (step 51): "Show AI sessions in the menu bar". It writes the menu bar
/// view model's `isShown` (which saves the setting), the one value the status item follows, so the icon comes and goes
/// at once. The view model comes from the environment (set by the Settings scene); without one the row is not shown.
struct MenuBarSessionsSettingsRow: View {
    @Environment(MenuBarSessionsViewModel.self) private var viewModel: MenuBarSessionsViewModel?

    var body: some View {
        if let viewModel {
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: Bindable(viewModel).isShown,
                title: Text("settings.general.aiAgents.menuBar", tableName: "Settings"),
                hint: Text("settings.general.aiAgents.menuBar.note", tableName: "Settings"),
                control: .menuBarSessions
            )
        }
    }
}
