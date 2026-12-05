import CoreKit
import SwiftUI

/// Settings → General, the notification rows at the end of the AI agents group (`AIAgentsSettingsSection`; step 50 W4,
/// moved from Settings → Shell in X3c): "Notify when a background tab needs attention" and the
/// long-command threshold stepper (disabled while the switch is off; its hint says it needs shell integration). When
/// macOS does not allow notifications, the switch's hint says so and a button opens System Settings → Notifications.
/// The view model comes from the environment (set by the Settings scene); without one the rows are not shown.
struct TerminalNotificationSettingsRows: View {
    @Environment(TerminalNotificationSettingsViewModel.self)
    private var viewModel: TerminalNotificationSettingsViewModel?
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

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
        let hint = Self.hint(viewModel, locale: locale)
        return SettingsRow(title: title, hint: hint) {
            HStack(spacing: scale.length(Layout.settingsRowControlGap)) {
                if viewModel.showsDeniedHint {
                    Button(action: viewModel.openNotificationSettings) {
                        Text("settings.shell.notifications.openSystemSettings", tableName: "Settings")
                    }
                    .buttonStyle(SecondaryChipButtonStyle())
                }
                SettingsSwitch(
                    isOn: Bindable(viewModel).notifiesInBackground, title: title, control: .notifiesInBackground
                )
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
                range: viewModel.longCommandRange, step: Limits.terminalLongCommandStepperStep,
                control: .longCommandNotification
            )
        }
    }

    private static func hint(_ viewModel: TerminalNotificationSettingsViewModel, locale: Locale) -> Text {
        if let error = viewModel.permissionError {
            return Text(verbatim: error.message(locale: locale))
        }
        if viewModel.showsDeniedHint {
            return Text("settings.shell.notifications.denied", tableName: "Settings")
        }
        return Text("settings.shell.notifications.background.note", tableName: "Settings")
    }
}
