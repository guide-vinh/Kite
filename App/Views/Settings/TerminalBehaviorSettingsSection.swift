import SwiftUI

/// Settings > Shell, Behaviour group: the Shift-Return new line switch (with a hint naming Claude
/// Code-style multi-line prompts), the New tabs open in segmented control, the copy on select switch, the single-click
/// image paths switch (IMAGECLICK) and the secure
/// input at password prompts switch (FR-TERM-88). (The ⌘V image switch and the background notification rows are in
/// Settings > General's AI agents group, `AIAgentsSettingsSection`, step 50 X3c.) The view model comes from the
/// environment (set by the Settings scene);
/// without one the group is not shown.
struct TerminalBehaviorSettingsSection: View {
    @Environment(TerminalBehaviorSettingsViewModel.self) private var viewModel: TerminalBehaviorSettingsViewModel?
    @Environment(\.locale) private var locale

    var body: some View {
        if let viewModel {
            SettingsGroup(title: Text("settings.terminal.behavior", tableName: "Settings")) {
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).shiftReturnSendsNewline,
                    title: Text("settings.terminal.behavior.shiftReturn", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.shiftReturn.note", tableName: "Settings"),
                    control: .shiftReturnSendsNewline
                )
                SettingsRowDivider()
                newTabFolderRow(viewModel)
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).copiesOnSelect,
                    title: Text("settings.terminal.behavior.copyOnSelect", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.copyOnSelect.note", tableName: "Settings"),
                    control: .terminalCopiesOnSelect
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).opensImagePathsOnClick,
                    title: Text("settings.terminal.behavior.imageClick", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.imageClick.note", tableName: "Settings"),
                    control: .terminalOpensImagePathsOnClick
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).opensFolderPathsOnClick,
                    title: Text("settings.terminal.behavior.folderClick", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.folderClick.note", tableName: "Settings"),
                    control: .terminalOpensFolderPathsOnClick
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: Bindable(viewModel).secureInputAtPasswordPrompts,
                    title: Text("settings.terminal.behavior.secureInput", tableName: "Settings"),
                    hint: Text("settings.terminal.behavior.secureInput.note", tableName: "Settings"),
                    control: .terminalSecureInput
                )
            }
        }
    }

    private func newTabFolderRow(_ viewModel: TerminalBehaviorSettingsViewModel) -> some View {
        let title = Text("settings.terminal.behavior.newTabFolder", tableName: "Settings")
        let hint = Text("settings.terminal.behavior.newTabFolder.note", tableName: "Settings")
        return SettingsRow(title: title, hint: hint) {
            SettingsSegmentedControl(
                selection: Bindable(viewModel).newTabFolder,
                options: viewModel.newTabFolderChoices,
                title: { Self.title(of: $0, locale: locale) },
                label: title
            )
            .settingsControl(.terminalNewTabFolder)
        }
    }

    private static func title(of choice: TerminalNewTabFolder, locale: Locale) -> String {
        let bundle = LocalizedBundle.bundle(for: locale)
        return String(localized: titleKey(of: choice), table: "Settings", bundle: bundle, locale: locale)
    }

    private static func titleKey(of choice: TerminalNewTabFolder) -> String.LocalizationValue {
        switch choice {
        case .projectFolder: "settings.terminal.behavior.newTabFolder.project"
        case .currentTabFolder: "settings.terminal.behavior.newTabFolder.current"
        }
    }
}
