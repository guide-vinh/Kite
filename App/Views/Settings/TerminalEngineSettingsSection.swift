import SwiftUI
import TerminalKit

/// Settings > Terminal, Kite terminal section: the "Kite terminal (beta)" switch for new tabs, the Option-as-Meta
/// picker, the scrollback stepper and the scroll-to-bottom-on-input switch (all three Kite terminal only). The view
/// model comes from the environment (set by the Settings scene); without one the section shows nothing.
struct TerminalEngineSettingsSection: View {
    @Environment(TerminalEngineSettingsViewModel.self) private var viewModel: TerminalEngineSettingsViewModel?
    @Environment(\.palette) private var palette
    @Environment(\.locale) private var locale

    var body: some View {
        if let viewModel {
            engineToggle(viewModel)
                .padding(.top, Layout.settingsSectionSpacing)
            optionAsMetaPicker(viewModel)
            scrollbackControl(viewModel)
            scrollToBottomToggle(viewModel)
        }
    }

    private func engineToggle(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        LabeledContent {
            VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                Toggle(isOn: Bindable(viewModel).usesKiteTerminal) {
                    Text("settings.terminal.engine.kite", tableName: "Settings")
                }
                note("settings.terminal.engine.kite.note")
            }
        } label: {
            Text("settings.terminal.engine", tableName: "Settings")
        }
    }

    private func optionAsMetaPicker(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        LabeledContent {
            VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                Picker(selection: Bindable(viewModel).optionAsMeta) {
                    ForEach(viewModel.optionAsMetaChoices, id: \.self) { choice in
                        Text(Self.title(of: choice), tableName: "Settings").tag(choice)
                    }
                } label: {
                    Text("settings.terminal.engine.optionAsMeta", tableName: "Settings")
                }
                .labelsHidden()
                note("settings.terminal.engine.kiteOnly")
            }
        } label: {
            Text("settings.terminal.engine.optionAsMeta", tableName: "Settings")
        }
    }

    private func scrollbackControl(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        let lines = viewModel.scrollbackText(locale: locale)
        let value = Text("settings.terminal.engine.scrollback.value \(lines)", tableName: "Settings")
        return LabeledContent {
            VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                HStack(spacing: Layout.spacingMedium) {
                    value
                        .monospacedDigit()
                    Stepper(
                        value: Bindable(viewModel).scrollbackLines,
                        in: viewModel.scrollbackRange,
                        step: Limits.scrollbackStepperStep
                    ) {
                        Text("settings.terminal.engine.scrollback", tableName: "Settings")
                    }
                    .labelsHidden()
                    .accessibilityLabel(Text("settings.terminal.engine.scrollback", tableName: "Settings"))
                    .accessibilityValue(value)
                }
                note("settings.terminal.engine.kiteOnly")
            }
        } label: {
            Text("settings.terminal.engine.scrollback", tableName: "Settings")
        }
    }

    private func scrollToBottomToggle(_ viewModel: TerminalEngineSettingsViewModel) -> some View {
        LabeledContent {
            VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                Toggle(isOn: Bindable(viewModel).scrollsToBottomOnInput) {
                    Text("settings.terminal.engine.scrollToBottomOnInput", tableName: "Settings")
                }
                note("settings.terminal.engine.kiteOnly")
            }
        } label: {
            Text("settings.terminal.engine.scrollToBottomOnInput", tableName: "Settings")
        }
    }

    private func note(_ key: LocalizedStringKey) -> some View {
        Text(key, tableName: "Settings")
            .font(Typography.callout)
            .foregroundStyle(palette.secondaryLabel)
            .fixedSize(horizontal: false, vertical: true)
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
