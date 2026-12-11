import SwiftUI

/// Settings > Appearance (Floating Glass spec §2): the theme as six swatches; then System / Light / Dark, the
/// Transparency switch (glass or flat shell) and the Show path bar switch (the editor's breadcrumb); then the UI text
/// size (Small / Medium / Large / Extra Large), the editor font size (the terminal's is in Settings > Terminal) and the
/// sidebar text size (Small / Medium / Large).
struct AppearanceSettingsView: View {
    @Bindable var appearance: AppearanceSettingsViewModel
    @Environment(\.uiScale) private var scale
    @Environment(\.locale) private var locale

    var body: some View {
        SettingsPane {
            SettingsGroup(title: Text("settings.appearance.theme", tableName: "Settings")) {
                ThemeGridView(selection: $appearance.appTheme)
                    .settingsControl(.theme)
                    .padding(scale.length(Layout.themeSwatchBoxPadding))
                    .frame(maxWidth: .infinity)
            }
            SettingsGroup(title: Text("settings.appearance.group.window", tableName: "Settings")) {
                modeRow
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $appearance.usesTransparency,
                    title: Text("settings.appearance.transparency", tableName: "Settings"),
                    hint: Text("settings.appearance.transparency.hint", tableName: "Settings"),
                    control: .usesTransparency
                )
                SettingsRowDivider()
                SettingsSwitchRow(
                    isOn: $appearance.showsPathBar,
                    title: Text("settings.appearance.pathBar", tableName: "Settings"),
                    hint: Text("settings.appearance.pathBar.hint", tableName: "Settings"),
                    control: .showsPathBar
                )
            }
            SettingsGroup(title: Text("settings.appearance.group.text", tableName: "Settings")) {
                textSizeRow
                SettingsRowDivider()
                editorSizeRow
                SettingsRowDivider()
                sidebarSizeRow
            }
        }
    }

    private var modeRow: some View {
        let title = Text("settings.appearance.mode", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.appearance.mode.hint", tableName: "Settings")) {
            SettingsSegmentedControl(
                selection: $appearance.appearance,
                options: AppearancePreference.allCases,
                title: { $0.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale) },
                label: title
            )
            .settingsControl(.appearanceMode)
        }
    }

    private var textSizeRow: some View {
        let title = Text("settings.appearance.textSize", tableName: "Settings")
        return SettingsRow(title: title, hint: Text("settings.appearance.textSize.hint", tableName: "Settings")) {
            SettingsSegmentedControl(
                selection: $appearance.uiTextSize,
                options: UITextSize.allCases,
                title: { $0.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale) },
                label: title
            )
            .settingsControl(.uiTextSize)
        }
    }

    private var editorSizeRow: some View {
        let title = Text("settings.appearance.editorSize", tableName: "Settings")
        let size = appearance.editorFontSizeText(locale: locale)
        let value = Text("settings.terminal.size.value \(size)", tableName: "Settings")
        return SettingsRow(title: title) {
            HStack(spacing: scale.length(Layout.settingsStepperGap)) {
                value
                    .uiFont(Typography.settingsRowTitle)
                    .monospacedDigit()
                Stepper(
                    value: $appearance.editorFontSize,
                    in: Limits.codeFontSizeRange,
                    step: Limits.fontSizeStepperStep
                ) {
                    title
                }
                .labelsHidden()
                .settingsControl(.editorFontSize)
                .accessibilityLabel(title)
                .accessibilityValue(value)
            }
        }
    }

    private var sidebarSizeRow: some View {
        let title = Text("settings.appearance.sidebarSize", tableName: "Settings")
        // UX2-36: the hint says how it relates to the interface text size above it.
        return SettingsRow(title: title, hint: Text("settings.appearance.sidebarSize.note", tableName: "Settings")) {
            SettingsSegmentedControl(
                selection: $appearance.sidebarTextSize,
                options: SidebarTextSize.allCases,
                title: { $0.title(bundle: LocalizedBundle.bundle(for: locale), locale: locale) },
                label: title
            )
            .settingsControl(.sidebarTextSize)
        }
    }
}
