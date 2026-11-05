import SwiftUI

/// Settings > Appearance: System / Light / Dark for the whole app, the theme as a grid of preview cards, the
/// Transparency toggle (glass or flat shell), the Show path bar toggle (the editor's breadcrumb), the editor font size
/// (the terminal's is in Settings > Terminal) and the
/// sidebar text size (Small / Medium / Large).
struct AppearanceSettingsView: View {
    @Bindable var appearance: AppearanceSettingsViewModel
    @Environment(\.locale) private var locale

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
                // Never wrapped: the longer labels below (Vietnamese) widen the label column, and the grid has a fixed
                // width, so the window grows to fit instead.
                Text("settings.appearance.theme", tableName: "Settings")
                    .fixedSize()
            }
            .padding(.bottom, Layout.settingsSectionSpacing)
            transparencyToggle
                .padding(.bottom, Layout.settingsSectionSpacing)
            pathBarToggle
                .padding(.bottom, Layout.settingsSectionSpacing)
            editorSizeControl
            sidebarSizePicker
        }
    }

    /// A 48 pt switch row (spec §2): the title over its hint, the switch at the trailing edge.
    private var transparencyToggle: some View {
        SettingsSwitchRow(
            isOn: $appearance.usesTransparency,
            title: Text("settings.appearance.transparency", tableName: "Settings"),
            hint: Text("settings.appearance.transparency.hint", tableName: "Settings")
        )
    }

    private var pathBarToggle: some View {
        Toggle(isOn: $appearance.showsPathBar) {
            Text("settings.appearance.pathBar", tableName: "Settings")
            Text("settings.appearance.pathBar.hint", tableName: "Settings")
        }
    }

    private var editorSizeControl: some View {
        let size = appearance.editorFontSizeText(locale: locale)
        let value = Text("settings.terminal.size.value \(size)", tableName: "Settings")
        return LabeledContent {
            HStack(spacing: Layout.spacingMedium) {
                value
                    .monospacedDigit()
                Stepper(
                    value: $appearance.editorFontSize,
                    in: Limits.codeFontSizeRange,
                    step: Limits.fontSizeStepperStep
                ) {
                    Text("settings.appearance.editorSize", tableName: "Settings")
                }
                .labelsHidden()
                .accessibilityLabel(Text("settings.appearance.editorSize", tableName: "Settings"))
                .accessibilityValue(value)
            }
        } label: {
            Text("settings.appearance.editorSize", tableName: "Settings")
        }
    }

    private var sidebarSizePicker: some View {
        Picker(selection: $appearance.sidebarTextSize) {
            ForEach(SidebarTextSize.allCases, id: \.self) { size in
                Text(size.titleKey, tableName: "Settings").tag(size)
            }
        } label: {
            Text("settings.appearance.sidebarSize", tableName: "Settings")
        }
        .pickerStyle(.segmented)
        .fixedSize()
    }
}
