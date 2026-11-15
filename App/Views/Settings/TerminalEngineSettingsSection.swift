import SwiftUI
import TerminalKit

/// Settings > Terminal, Kite terminal group: the "Kite terminal (beta)" switch for new tabs, the Option-as-Meta
/// segmented control, the scrollback stepper and the scroll-to-bottom-on-input switch (all three Kite terminal only,
/// said in their hints, and disabled while new tabs use SwiftTerm, UX2-35). The view model comes from the environment
/// (set by the Settings scene); without one the group is not shown.
struct TerminalEngineSettingsSection: View {
    @Environment(\.uiScale) private var scale
    @Environment(TerminalEngineSettingsViewModel.self) private var viewModel: TerminalEngineSettingsViewModel?
    @Environment(\.locale) private var locale

    var body: some View {
        if let viewModel {
            SettingsGroup(title: Text("settings.terminal.engine", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).usesKiteTerminal,
                    title: Text("settings.terminal.engine.kite", tableName: "Settings"),
                    hint: Text("settings.terminal.engine.kite.note", tableName: "Settings")
                )
                SettingsRowDivider()
                optionAsMetaRow(viewModel)
                    .disabled(!viewModel.areKiteOnlySettingsEnabled)
                SettingsRowDivider()
                scrollbackRow(viewModel)
                    .disabled(!viewModel.areKiteOnlySettingsEnabled)
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).scrollsToBottomOnInput,
                    title: Text("settings.terminal.engine.scrollToBottomOnInput", tableName: "Settings"),
                    hint: kiteOnly
                )
                .disabled(!viewModel.areKiteOnlySettingsEnabled)
            }
        }
    }

    private func optionAsMetaRow(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        let title = Text("settings.terminal.engine.optionAsMeta", tableName: "Settings")
        return SettingsRow(title: title, hint: kiteOnly) {
            SettingsSegmentedControl(
                selection: Bindable(viewModel).optionAsMeta,
                options: viewModel.optionAsMetaChoices,
                title: { Text(Self.title(of: $0), tableName: "Settings") },
                label: title
            )
        }
    }

    private func scrollbackRow(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        let title = Text("settings.terminal.engine.scrollback", tableName: "Settings")
        let lines = viewModel.scrollbackText(locale: locale)
        let value = Text("settings.terminal.engine.scrollback.value \(lines)", tableName: "Settings")
        return SettingsRow(title: title, hint: kiteOnly) {
            HStack(spacing: scale.length(Layout.settingsStepperGap)) {
                value
                    .uiFont(Typography.settingsRowTitle)
                    .monospacedDigit()
                Stepper(
                    value: Bindable(viewModel).scrollbackLines,
                    in: viewModel.scrollbackRange,
                    step: Limits.scrollbackStepperStep
                ) {
                    title
                }
                .labelsHidden()
                .accessibilityLabel(title)
                .accessibilityValue(value)
            }
        }
    }

    private var kiteOnly: Text {
        Text("settings.terminal.engine.kiteOnly", tableName: "Settings")
    }

    private static func title(of choice: KiteOptionAsMeta) -> LocalizedStringKey {
        switch choice {
        case .off: "settings.terminal.engine.optionAsMeta.off"
        case .left: "settings.terminal.engine.optionAsMeta.left"
        case .right: "settings.terminal.engine.optionAsMeta.right"
        case .both: "settings.terminal.engine.optionAsMeta.both"
        }
    }
}
