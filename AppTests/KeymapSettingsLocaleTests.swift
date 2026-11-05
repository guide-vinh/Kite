@testable import Kite
import SwiftUI
import Testing

/// Piece E4 addition: Settings → Keymap follows SwiftUI's `\.locale` (the VI renders showed English action names,
/// because the table resolved its titles with the process's language): the pane's rows follow its `\.locale`.
@MainActor
struct KeymapSettingsLocaleTests {
    @Test func localizedBundleFollowsTheLanguage() {
        let vietnamese = LocalizedBundle.bundle(for: Locale(identifier: "vi_VN"))
        #expect(vietnamese.bundleURL.lastPathComponent == "vi.lproj")
        let english = LocalizedBundle.bundle(for: Locale(identifier: "en_US"))
        #expect(english.bundleURL.lastPathComponent == "en.lproj")
        #expect(LocalizedBundle.bundle(for: Locale(identifier: "xx")) == Bundle.main, "no table: the system's choice")
    }

    /// The rows the pane builds from its `\.locale` (`KeymapSettingsView` passes the locale and its `.lproj`): in
    /// Vietnamese the action names are the Vietnamese ones, and no row keeps an English name that has a translation.
    @Test func rowsFollowTheEnvironmentLanguage() throws {
        let model = KeymapSettingsViewModel(store: FakeSettingsStore())
        let locale = Locale(identifier: "vi_VN")
        let rows = model.rows(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let english = try LocalizationBundle.bundle(for: "en")
        let quickOpen = try #require(rows.first { $0.kind == .action(.quickOpen) })
        #expect(quickOpen.title == ShortcutAction.quickOpen.title(bundle: vietnamese))
        let translated = ShortcutAction.allCases.filter { $0.title(bundle: vietnamese) != $0.title(bundle: english) }
        #expect(translated.count > ShortcutAction.allCases.count / 2)
        for action in translated {
            let row = rows.first { $0.kind == .action(action) }
            #expect(row?.title == action.title(bundle: vietnamese), "\(action)")
        }
    }
}
