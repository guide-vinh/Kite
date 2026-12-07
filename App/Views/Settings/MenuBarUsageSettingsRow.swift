import SwiftUI

/// Settings → General, AI agents group, under the menu bar switch: "Show account usage beside the menu bar icon". Off
/// with the icon itself. The view model comes from the environment, as `MenuBarSessionsSettingsRow`'s.
struct MenuBarUsageSettingsRow: View {
    @Environment(MenuBarSessionsViewModel.self) private var viewModel: MenuBarSessionsViewModel?

    var body: some View {
        if let viewModel {
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: Bindable(viewModel.usage).showsNumber,
                title: Text("settings.general.aiAgents.menuBarUsage", tableName: "Settings"),
                hint: Text("settings.general.aiAgents.menuBarUsage.note", tableName: "Settings"),
                control: .menuBarUsage
            )
            .disabled(!viewModel.isShown)
        }
    }
}
