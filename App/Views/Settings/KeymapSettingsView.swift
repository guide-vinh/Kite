import SwiftUI

/// Settings > Keymap: the preset picker (JetBrains (macOS) or Kite classic) and a read-only table of every action with
/// its shortcut in that preset, filtered by the search field. Choosing a preset takes effect at once in every window.
struct KeymapSettingsView: View {
    @Bindable var viewModel: KeymapSettingsViewModel
    @Environment(\.palette) private var palette

    var body: some View {
        SettingsPane {
            LabeledContent {
                VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                    Picker(selection: $viewModel.preset) {
                        ForEach(KeymapPreset.allCases) { preset in
                            Text(verbatim: preset.displayName()).tag(preset)
                        }
                    } label: {
                        Text("settings.keymap.preset", tableName: "Settings")
                    }
                    .labelsHidden()
                    .fixedSize()
                    .settingsControl(.keymapPreset)
                    Text("settings.keymap.preset.note", tableName: "Settings")
                        .font(Typography.callout)
                        .foregroundStyle(palette.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } label: {
                Text("settings.keymap.preset", tableName: "Settings")
            }
            LabeledContent {
                VStack(alignment: .leading, spacing: Layout.spacingMedium) {
                    TextField(
                        text: $viewModel.searchText,
                        prompt: Text("settings.keymap.search.prompt", tableName: "Settings")
                    ) {
                        Text("settings.keymap.search", tableName: "Settings")
                    }
                    .textFieldStyle(.roundedBorder)
                    .settingsControl(.keymapShortcuts)
                    .labelsHidden() // The row's "Shortcuts" label names it; the hidden label stays for VoiceOver.
                    KeymapTableView(rows: viewModel.rows)
                }
            } label: {
                Text("settings.keymap.shortcuts", tableName: "Settings")
            }
        }
    }
}
