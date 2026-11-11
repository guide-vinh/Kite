import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings → General → Restore terminal tabs (FR-TERM-18): the typed key and its default, the view model reading and
/// writing it, the row's English and Vietnamese text, and Search Everywhere finding the control.
@MainActor
struct RestoreTerminalTabsSettingsTests {
    private let store = FakeSettingsStore()

    @Test func theSwitchReadsAndWritesItsKey() {
        #expect(GeneralSettingsViewModel(store: store).restoresTerminalTabs)
        #expect(!store.hasValue(for: AppSettings.restoresTerminalTabs))
        GeneralSettingsViewModel(store: store).restoresTerminalTabs = false
        #expect(!store.value(for: AppSettings.restoresTerminalTabs))
        #expect(!GeneralSettingsViewModel(store: store).restoresTerminalTabs)
    }

    @Test(arguments: [
        ("en", "Restore terminal tabs", "names and folders", "not run again"),
        ("vi", "Khôi phục các tab terminal", "tên và thư mục", "không được chạy lại"),
    ])
    func theRowsTextInBothLanguages(language: String, title: String, note: String, noRerun: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let text = { (key: String) in bundle.localizedString(forKey: key, value: nil, table: "Settings") }
        #expect(text("settings.general.restoresTerminalTabs") == title)
        #expect(text("settings.general.restoresTerminalTabs.note").contains(note))
        #expect(text("settings.general.restoresTerminalTabs.note").contains(noRerun))
    }

    @Test func searchEverywhereFindsTheControlOnTheGeneralTab() throws {
        #expect(SettingsControl.restoresTerminalTabs.tab == .general)
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        let control = SettingsControl.restoresTerminalTabs
        #expect(control.title(bundle: bundle, locale: locale) == "Khôi phục các tab terminal")
        #expect(control.keywords(bundle: bundle, locale: locale).contains("mở lại"))
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(control.keywords(bundle: english, locale: Locale(identifier: "en")).contains("reopen"))
    }
}
