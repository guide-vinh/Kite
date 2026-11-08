import SwiftUI

/// Settings > Keymap (Floating Glass spec §2 groups): the preset picker (JetBrains (macOS) or Kite classic) with its
/// note, then the shortcuts group: the search field over a read-only table of every action with its shortcut in that
/// preset. Choosing a preset takes effect at once in every window. Names follow the environment's `\.locale`.
struct KeymapSettingsView: View {
    @Bindable var viewModel: KeymapSettingsViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale
    @Environment(\.palette) private var palette
    @FocusState private var isSearchFocused: Bool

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
        return TextField(
            text: $viewModel.searchText,
            prompt: Text("settings.keymap.search.prompt", tableName: "Settings")
                .foregroundStyle(palette.asset(SettingsControlStyle.textFieldPlaceholder))
        ) {
            Text("settings.keymap.search", tableName: "Settings")
        }
        .textFieldStyle(.plain)
        .uiFont(Typography.settingsRowTitle)
        .foregroundStyle(palette.asset(SettingsControlStyle.textFieldText))
        .labelsHidden() // The group's "Shortcuts" title names it; the hidden label stays for VoiceOver.
        .focused($isSearchFocused)
        .focusEffectDisabled()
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
