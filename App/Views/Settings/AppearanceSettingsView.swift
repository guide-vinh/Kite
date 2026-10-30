import SwiftUI

/// Settings > Appearance: System / Light / Dark for the whole app, and the theme as a grid of preview cards.
struct AppearanceSettingsView: View {
    @Bindable var appearance: AppearanceSettingsViewModel

    var body: some View {
        SettingsPane {
            Picker(selection: $appearance.appearance) {
                ForEach(AppearancePreference.allCases, id: \.self) { preference in
                    Text(preference.titleKey, tableName: "Settings").tag(preference)
                }
            } label: {
                Text("settings.appearance.mode", tableName: "Settings")
            }
            .pickerStyle(.segmented)
            .fixedSize()
            .padding(.bottom, Layout.settingsSectionSpacing)
            LabeledContent {
                ThemeGridView(selection: $appearance.appTheme)
                    // The form aligns a label with its content's first baseline; the grid's would be its last card
                    // name, so "Theme" is aligned with the top of the first row instead.
                    .alignmentGuide(.firstTextBaseline) { $0[.top] + Layout.themeGridLabelBaselineOffset }
            } label: {
                Text("settings.appearance.theme", tableName: "Settings")
            }
        }
    }
}
