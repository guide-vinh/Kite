import SwiftUI

/// Settings > General, Updates group: the "Check for updates automatically" switch. Its hint says what the check
/// reads (the release feed only), or that updates are off in a build without an updater (then the row is disabled:
/// switch, title and hint dimmed). The view model comes from the
/// environment (set by the Settings scene); without one the group is not shown.
struct UpdatesSettingsSection: View {
    @Environment(UpdatesViewModel.self) private var viewModel: UpdatesViewModel?

    var body: some View {
        if let viewModel {
            SettingsGroup(title: Text("settings.general.updates", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).checksAutomatically,
                    title: Text("settings.general.checksForUpdates", tableName: "Settings"),
                    hint: viewModel.isAvailable
                        ? Text("settings.general.checksForUpdates.note", tableName: "Settings")
                        : Text("settings.general.checksForUpdates.unavailable", tableName: "Settings"),
                    control: .checksForUpdates
                )
                .disabled(!viewModel.isSwitchEnabled)
            }
        }
    }
}
