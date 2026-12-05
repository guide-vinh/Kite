import SwiftUI

/// Settings > Editor: soft wrap by default, Show whitespace, auto-close and the tab width (Editing), the preview tab (Tabs, moved
/// here from General in step 44), and the save clean-ups (On save, with a footnote). Every switch writes its setting
/// at once and reaches every open editor through the shared models. Each title is a literal, so the compiler extracts
/// it.
struct EditorSettingsView: View {
    @Bindable var editor: EditorSettingsViewModel
    @Bindable var general: GeneralSettingsViewModel

    var body: some View {
        SettingsPane {
            editing
            tabs
            onSave
        }
        .onAppear {
            general.refresh()
        }
    }

    private var editing: some View {
        SettingsGroup(title: Text("settings.editor.editing", tableName: "Settings")) {
            SettingsSwitchRow(
                isOn: $editor.wrapsLinesByDefault,
                title: Text("settings.editor.softWrap", tableName: "Settings"),
                hint: Text("settings.editor.softWrap.note", tableName: "Settings"),
                control: .softWrapByDefault
            )
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $editor.showsWhitespace,
                title: Text("settings.editor.showWhitespace", tableName: "Settings"),
                hint: Text("settings.editor.showWhitespace.note", tableName: "Settings"),
                control: .showsWhitespace
            )
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $editor.autoClosesBrackets,
                title: Text("settings.editor.autoClose", tableName: "Settings"),
                hint: Text("settings.editor.autoClose.note", tableName: "Settings"),
                control: .autoClosesBrackets
            )
            SettingsRowDivider()
            tabWidthRow
        }
    }

    /// AUDIT3 ST16: columns per tab stop, for editors and diff tabs.
    private var tabWidthRow: some View {
        let title = Text("settings.editor.tabWidth", tableName: "Settings")
        let value = Text("settings.editor.tabWidth.value \(editor.tabWidth)", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.editor.tabWidth.note", tableName: "Settings")) {
            SettingsStepperControl(
                value: value, title: title, number: $editor.tabWidth, range: Limits.editorTabWidthRange,
                step: Limits.editorTabWidthStep, control: .editorTabWidth
            )
        }
    }

    private var tabs: some View {
        SettingsGroup(title: Text("settings.editor.tabs", tableName: "Settings")) {
            SettingsSwitchRow(
                isOn: $general.usesPreviewTab,
                title: Text("settings.general.usesPreviewTab", tableName: "Settings"),
                hint: Text("settings.general.usesPreviewTab.note", tableName: "Settings"),
                control: .usesPreviewTab
            )
        }
    }

    private var onSave: some View {
        SettingsGroup(
            title: Text("settings.editor.onSave", tableName: "Settings"),
            footnote: Text("settings.editor.onSave.note", tableName: "Settings")
        ) {
            SettingsSwitchRow(
                isOn: $editor.trimsTrailingWhitespaceOnSave,
                title: Text("settings.editor.trimTrailingWhitespace", tableName: "Settings"),
                hint: Text("settings.editor.trimTrailingWhitespace.note", tableName: "Settings"),
                control: .trimsTrailingWhitespaceOnSave
            )
            SettingsRowDivider()
            SettingsSwitchRow(
                isOn: $editor.ensuresFinalNewlineOnSave,
                title: Text("settings.editor.finalNewline", tableName: "Settings"),
                control: .ensuresFinalNewlineOnSave
            )
        }
    }
}
