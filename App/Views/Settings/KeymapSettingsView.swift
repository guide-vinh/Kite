import SwiftUI

/// Settings > Keymap (Floating Glass spec §2 groups): the preset picker (JetBrains (macOS) or Kite classic) with its
/// note, then the shortcuts group: the search field over a read-only table of every action with its shortcut in that
/// preset. Choosing a preset takes effect at once in every window.
struct KeymapSettingsView: View {
    @Bindable var viewModel: KeymapSettingsViewModel

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Text("settings.keymap.preset", tableName: "Settings")) {
                presetRow
            }
            SettingsGroup(title: Text("settings.keymap.shortcuts", tableName: "Settings")) {
                searchField
                SettingsRowDivider()
                KeymapTableView(rows: viewModel.rows)
            }
        }
    }

    private var presetRow: some View {
        let title = Text("settings.keymap.preset", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.keymap.preset.note", tableName: "Settings")) {
            Picker(selection: $viewModel.preset) {
                ForEach(KeymapPreset.allCases) { preset in
                    Text(verbatim: preset.displayName()).tag(preset)
                }
            } label: {
                title
            }
            .labelsHidden()
            .settingsControl(.keymapPreset)
        }
    }

    private var searchField: some View {
        TextField(
            text: $viewModel.searchText,
            prompt: Text("settings.keymap.search.prompt", tableName: "Settings")
        ) {
            Text("settings.keymap.search", tableName: "Settings")
        }
        .textFieldStyle(.roundedBorder)
        .settingsControl(.keymapShortcuts)
        .labelsHidden() // The group's "Shortcuts" title names it; the hidden label stays for VoiceOver.
        .padding(.horizontal, Layout.settingsRowHorizontalPadding)
        .frame(minHeight: Layout.settingsRowHeight)
    }
}
