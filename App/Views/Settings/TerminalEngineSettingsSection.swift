import SwiftUI
import TerminalKit

/// Settings > Shell, Kite terminal group (the pane's last group): the Option-as-Meta segmented control, the scrollback
/// stepper and the scroll-to-bottom-on-input switch. The view model comes from the environment (set by the Settings
/// scene); without one the group is not shown.
struct TerminalEngineSettingsSection: View {
    @Environment(TerminalEngineSettingsViewModel.self) private var viewModel: TerminalEngineSettingsViewModel?
    @Environment(\.locale) private var locale

    var body: some View {
        if let viewModel {
            SettingsGroup(title: Text("settings.terminal.engine", tableName: "Settings")) {
                optionAsMetaRow(viewModel)
                SettingsRowDivider()
                scrollbackRow(viewModel)
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).scrollsToBottomOnInput,
                    title: Text("settings.terminal.engine.scrollToBottomOnInput", tableName: "Settings"),
                    hint: kiteOnly,
                    control: .scrollsToBottomOnInput
                )
            }
        }
    }

    private func optionAsMetaRow(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        let title = Text("settings.terminal.engine.optionAsMeta", tableName: "Settings")
        return SettingsRow(title: title, hint: kiteOnly) {
            SettingsSegmentedControl(
                selection: Bindable(viewModel).optionAsMeta,
                options: viewModel.optionAsMetaChoices,
                title: { Self.title(of: $0, locale: locale) },
                label: title
            )
            .settingsControl(.optionAsMeta)
        }
    }

    private func scrollbackRow(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        let title = Text("settings.terminal.engine.scrollback", tableName: "Settings")
        let lines = viewModel.scrollbackText(locale: locale)
        let value = Text("settings.terminal.engine.scrollback.value \(lines)", tableName: "Settings")
        let hint = Text("settings.terminal.engine.scrollback.hint", tableName: "Settings")
        return SettingsRow(title: title, hint: hint) {
            SettingsStepperControl(
                value: value,
                title: title,
                number: Bindable(viewModel).scrollbackLines,
                range: viewModel.scrollbackRange,
                step: Limits.scrollbackStepperStep,
                control: .scrollbackLines
            )
        }
    }

    private var kiteOnly: Text {
        Text("settings.terminal.engine.kiteOnly", tableName: "Settings")
    }

    private static func title(of choice: KiteOptionAsMeta, locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        return String(localized: titleKey(of: choice), table: "Settings", bundle: bundle, locale: locale)
    }

    private static func titleKey(of choice: KiteOptionAsMeta) -> String.LocalizationValue {
        switch choice {
        case .off: "settings.terminal.engine.optionAsMeta.off"
        case .left: "settings.terminal.engine.optionAsMeta.left"
        case .right: "settings.terminal.engine.optionAsMeta.right"
        case .both: "settings.terminal.engine.optionAsMeta.both"
        }
    }
}
