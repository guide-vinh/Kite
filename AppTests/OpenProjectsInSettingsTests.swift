import CoreKit
import Foundation
@testable import Kite
import Testing

/// Settings → General → Open projects in (brief 42c): the typed key and its default, the view model reading and
/// writing it, the row's English and Vietnamese text, and Search Everywhere finding the control.
@MainActor
struct OpenProjectsInSettingsTests {
    private let store = FakeSettingsStore()

    @Test func theRowReadsAndWritesItsKey() {
        #expect(GeneralSettingsViewModel(store: store).projectOpenTarget == .currentWindow)
        let viewModel = GeneralSettingsViewModel(store: store)
        viewModel.projectOpenTarget = .newWindow
        #expect(store.value(for: AppSettings.projectOpenTarget) == .newWindow)
        #expect(GeneralSettingsViewModel(store: store).projectOpenTarget == .newWindow)
    }

    /// The router reads the key at each open, so a change applies to the next open without a relaunch.
    @Test func theRouterFollowsAChangeAtTheNextOpen() {
        let fixture = ProjectWindowsFixture(target: .currentWindow)
        let current = fixture.window([ProjectWindowsFixture.harbor])
        fixture.windows.windowBecameKey(current)
        GeneralSettingsViewModel(store: fixture.store).projectOpenTarget = .newWindow
        #expect(fixture.router.place(ProjectWindowsFixture.meadow) != .shown(current))
        GeneralSettingsViewModel(store: fixture.store).projectOpenTarget = .currentWindow
        #expect(fixture.router.place(ProjectWindowsFixture.lantern) == .shown(current))
    }

    @Test(arguments: [
        ("en", "Open projects in", "Current window", "New window", "Projects"),
        ("vi", "Mở dự án trong", "Cửa sổ hiện tại", "Cửa sổ mới", "Dự án"),
    ])
    func theRowsTextInBothLanguages(
        language: String, title: String, current: String, new: String, group: String
    ) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let text = { (key: String) in bundle.localizedString(forKey: key, value: nil, table: "Settings") }
        #expect(text("settings.general.openProjectsIn") == title)
        #expect(text("settings.general.openProjectsIn.currentWindow") == current)
        #expect(text("settings.general.openProjectsIn.newWindow") == new)
        #expect(text("settings.general.projects") == group)
    }

    @Test func searchEverywhereFindsTheControlOnTheGeneralTab() throws {
        #expect(SettingsControl.projectOpenTarget.tab == .general)
        let bundle = try LocalizationBundle.bundle(for: "vi")
        let locale = Locale(identifier: "vi")
        #expect(SettingsControl.projectOpenTarget.title(bundle: bundle, locale: locale) == "Mở dự án trong")
        #expect(SettingsControl.projectOpenTarget.keywords(bundle: bundle, locale: locale).contains("cửa sổ mới"))
    }

    @Test func anUnknownStoredValueReadsAsTheDefault() {
        let raw = SettingsKey<String>(name: AppSettings.projectOpenTarget.name, defaultValue: "")
        store.set("sideways", for: raw)
        #expect(store.value(for: AppSettings.projectOpenTarget) == .currentWindow)
    }
}
