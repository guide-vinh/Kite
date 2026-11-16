import CoreKit
import SwiftUI

/// Settings → Shell, the notification rows at the end of the Behavior group (step 50 W4; a group of their own pushed
/// the pane's last row 20 pt past the window at Extra Large): "Notify when a background tab needs attention" and the
/// long-command threshold stepper (disabled while the switch is off; its hint says it needs shell integration). When
/// macOS does not allow notifications, the switch's hint says so and a button opens System Settings → Notifications.
/// The view model comes from the environment (set by the Settings scene); without one the rows are not shown.
struct TerminalNotificationSettingsRows: View {
    @Environment(TerminalNotificationSettingsViewModel.self)
    private var viewModel: TerminalNotificationSettingsViewModel?
    @Environment(\.uiScale) private var scale

    var body: some View {
        if let viewModel {
            SettingsRowDivider()
            switchRow(viewModel)
                .task { await viewModel.refreshPermission() }
            SettingsRowDivider()
            longCommandRow(viewModel)
                .disabled(!viewModel.notifiesInBackground)
        }
    }

    private func switchRow(_ viewModel: TerminalNotificationSettingsViewModel) -> some View {
        let title = Text("settings.shell.notifications.background", tableName: "Settings")
        let hint = Self.hint(viewModel)
        return SettingsRow(title: title, hint: hint) {
            HStack(spacing: scale.length(Layout.settingsRowControlGap)) {
                if viewModel.showsDeniedHint {
                    Button(action: viewModel.openNotificationSettings) {
                        Text("settings.shell.notifications.openSystemSettings", tableName: "Settings")
                    }
                    .buttonStyle(SecondaryChipButtonStyle())
                }
                SettingsSwitch(isOn: Bindable(viewModel).notifiesInBackground, title: title, control: nil)
                    .accessibilityLabel(title)
                    .accessibilityHint(hint)
            }
        }
        .accessibilityElement(children: .contain)
    }

    private func longCommandRow(_ viewModel: TerminalNotificationSettingsViewModel) -> some View {
        let title = Text("settings.shell.notifications.longCommand", tableName: "Settings")
        let value = Text(
            "settings.shell.notifications.longCommand.value \(viewModel.longCommandSeconds)",
            tableName: "Settings"
        )
        return SettingsRow(
            title: title,
            hint: Text("settings.shell.notifications.longCommand.note", tableName: "Settings")
        ) {
            SettingsStepperControl(
                value: value, title: title, number: Bindable(viewModel).longCommandSeconds,
                range: viewModel.longCommandRange, step: Limits.terminalLongCommandStepperStep
            )
        }
    }

    private static func hint(_ viewModel: TerminalNotificationSettingsViewModel) -> Text {
        if let error = viewModel.permissionError {
            return Text(verbatim: error)
        }
        if viewModel.showsDeniedHint {
            return Text("settings.shell.notifications.denied", tableName: "Settings")
        }
        return Text("settings.shell.notifications.background.note", tableName: "Settings")
    }
}
