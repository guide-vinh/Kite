import SwiftUI

/// Settings > Keymap (Floating Glass spec §2 groups): the preset picker (JetBrains (macOS) or Kite classic) with its
/// note, then the shortcuts group: the search field over a read-only table of every action with its shortcut in that
/// preset. Choosing a preset takes effect at once in every window. Names follow the environment's `\.locale`.
struct KeymapSettingsView: View {
    @Bindable var viewModel: KeymapSettingsViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @Environment(\.palette) private var palette
    @State private var isSearchFocused = false

    /// The string tables of the environment's language (action names, glyphs, preset names).
    private var bundle: Bundle {
        LocalizedBundle.bundle(for: locale)
    }

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Text("settings.keymap.preset", tableName: "Settings")) {
                presetRow
            }
            SettingsGroup(title: Text("settings.keymap.shortcuts", tableName: "Settings")) {
                searchField
                SettingsRowDivider()
                KeymapTableView(rows: viewModel.rows(bundle: bundle, locale: locale))
            }
        }
    }

    private var presetRow: some View {
        let title = Text("settings.keymap.preset", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.keymap.preset.note", tableName: "Settings")) {
            Picker(selection: $viewModel.preset) {
                ForEach(KeymapPreset.allCases) { preset in
                    Text(verbatim: preset.displayName(bundle: bundle, locale: locale)).tag(preset)
                }
            } label: {
                title
            }
            .labelsHidden()
            .settingsControl(.keymapPreset)
        }
    }

    private var searchField: some View {
        let plate = RoundedRectangle(cornerRadius: Layout.Radius.group, style: .continuous)
        // The group's "Shortcuts" title names it; the label is for VoiceOver.
        return SettingsTextField(
            text: $viewModel.searchText,
            placeholder: String(
                localized: "settings.keymap.search.prompt", table: "Settings", bundle: bundle, locale: locale
            ),
            accessibilityLabel: String(
                localized: "settings.keymap.search", table: "Settings", bundle: bundle, locale: locale
            ),
            isFocused: $isSearchFocused
        )
        .settingsControl(.keymapShortcuts)
        .padding(.horizontal, scale.length(Layout.settingsTextFieldHorizontalPadding))
        .frame(height: scale.length(Layout.settingsTextFieldHeight))
        .background(palette.asset(SettingsControlStyle.textFieldFill), in: plate)
        .overlay {
            plate.strokeBorder(palette.asset(SettingsControlStyle.textFieldEdge), lineWidth: Layout.hairlineWidth)
        }
        .modifier(SettingsFocusRing(shape: plate, isFocused: isSearchFocused))
        .padding(.horizontal, scale.length(Layout.settingsRowHorizontalPadding))
        .frame(minHeight: scale.length(Layout.settingsRowHeight))
    }
}
