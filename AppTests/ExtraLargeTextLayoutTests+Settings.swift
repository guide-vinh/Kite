import AppKit
@testable import Kite
import SwiftUI
import Testing

/// Settings rows at Extra Large in Vietnamese: each real `SettingsRow` with its real control, hosted at its ideal width
/// (title on one line, no hint: hints wrap by design), fits the width a row gets inside the Extra Large Settings window
/// (the window less the gutters and the pane's padding).
extension ExtraLargeTextLayoutTests {
    /// The width of a Settings row at Extra Large.
    private static var settingsRowWidth: CGFloat {
        scale.length(Layout.settingsWindowWidth) - 2 * Layout.panelGutter
            - 2 * scale.length(Layout.settingsBodyHorizontalPadding)
    }

    private static func settingsTitle(_ key: String) throws -> Text {
        try Text(verbatim: vietnamese(key, table: "Settings"))
    }

    private static func segmented<Value: Hashable>(
        _ options: [Value],
        title: @escaping (Value) -> String
    ) -> some View {
        SettingsSegmentedControl(
            selection: .constant(options[0]), options: options, title: title, label: Text(verbatim: "")
        )
    }

    /// The row's ideal width at Extra Large in Vietnamese.
    private static func rowWidth(_ key: String, control: some View) throws -> CGFloat {
        try fittingSize(of: SettingsRow(title: settingsTitle(key)) { control }).width
    }

    @Test func appearanceRowsFitTheSettingsWindow() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        let rows: [(String, CGFloat)] = try [
            ("settings.appearance.mode", Self.rowWidth(
                "settings.appearance.mode",
                control: Self.segmented(AppearancePreference.allCases) { $0.title(bundle: bundle, locale: locale) }
            )),
            ("settings.appearance.textSize", Self.rowWidth(
                "settings.appearance.textSize",
                control: Self.segmented(UITextSize.allCases) { $0.title(bundle: bundle, locale: locale) }
            )),
            ("settings.appearance.sidebarSize", Self.rowWidth(
                "settings.appearance.sidebarSize",
                control: Self.segmented(SidebarTextSize.allCases) { $0.title(bundle: bundle, locale: locale) }
            )),
            ("settings.appearance.editorSize", Self.rowWidth(
                "settings.appearance.editorSize", control: Self.stepperControl
            )),
        ]
        for (key, width) in rows {
            #expect(width > 0)
            #expect(width <= Self.settingsRowWidth, "\(key): \(width) > \(Self.settingsRowWidth)")
        }
    }

    @Test func switchRowsFitTheSettingsWindow() throws {
        for key in [
            "settings.appearance.transparency", "settings.appearance.pathBar", "settings.general.showHidden",
            "settings.general.respectGitignore", "settings.general.usesPreviewTab", "settings.editor.softWrap",
            "settings.editor.showWhitespace", "settings.editor.autoClose", "settings.editor.trimTrailingWhitespace",
            "settings.editor.finalNewline",
        ] {
            let title = try Self.settingsTitle(key)
            let width = Self.fittingSize(of: SettingsRow(title: title) {
                SettingsSwitch(isOn: .constant(true), title: title, control: nil)
            }).width
            #expect(width <= Self.settingsRowWidth, "\(key): \(width) > \(Self.settingsRowWidth)")
        }
    }

    /// Step 49 fix round 1 item 5: the General rows step 49 added (and Restore terminal tabs above them), in English
    /// and Vietnamese, with their switch: the title stays on one line in the Extra Large Settings window. Their hints
    /// wrap by design (`SettingsRow`), so they are never cut.
    @Test(arguments: ["en", "vi"])
    func generalTerminalRowsFitTheSettingsWindow(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        for key in [
            "settings.general.restoresTerminalTabs", "settings.general.restoresTerminalOutput",
            "settings.general.shellIntegration", "settings.general.commandHistory",
        ] {
            let value = bundle.localizedString(forKey: key, value: nil, table: "Settings")
            #expect(value != key, "\(language) \(key) is translated")
            let title = Text(verbatim: value)
            let width = Self.fittingSize(of: SettingsRow(title: title) {
                SettingsSwitch(isOn: .constant(true), title: title, control: nil)
            }).width
            #expect(width <= Self.settingsRowWidth, "\(language) \(key): \(width) > \(Self.settingsRowWidth)")
        }
    }

    /// The editor font size row's control as `AppearanceSettingsView` builds it: the value in the row title font,
    /// then the stepper.
    private static var stepperControl: some View {
        HStack(spacing: scale.length(Layout.settingsStepperGap)) {
            Text(verbatim: "12,5 pt")
                .font(scale.font(Typography.settingsRowTitle))
                .monospacedDigit()
            Stepper(value: .constant(Layout.editorDefaultFontSize), in: Limits.codeFontSizeRange) {
                Text(verbatim: "")
            }
            .labelsHidden()
        }
    }
}
