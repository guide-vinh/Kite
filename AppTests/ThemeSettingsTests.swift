import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The theme settings keys persist through the real `UserDefaultsSettingsStore` (a temporary suite per test), and an
/// unknown stored value (e.g. a removed theme) falls back to the default.
final class ThemeSettingsTests {
    private let suite: TemporaryDefaultsSuite
    private let defaults: UserDefaults
    private let store: UserDefaultsSettingsStore

    init() throws {
        suite = try TemporaryDefaultsSuite()
        defaults = suite.defaults
        store = UserDefaultsSettingsStore(
            defaults: defaults,
            logger: Logger(subsystem: "kite.tests", category: "ThemeSettingsTests")
        )
    }

    deinit {
        suite.remove()
    }

    @Test func keysAndDefaults() {
        #expect(AppSettings.appTheme.name == "appearance.theme")
        #expect(AppSettings.appearance.name == "appearance.mode")
        #expect(AppSettings.terminalTheme.name == "terminal.theme")
        #expect(AppSettings.terminalFontName.name == "terminal.fontName")
        #expect(AppSettings.terminalFontSize.name == "terminal.fontSize")
        #expect(store.value(for: AppSettings.appTheme) == .kiteSky)
        #expect(store.value(for: AppSettings.appearance) == .system)
        #expect(store.value(for: AppSettings.terminalTheme) == .matchAppTheme)
    }

    @Test(arguments: ThemeID.allCases)
    func roundTripsEveryAppTheme(theme: ThemeID) {
        store.set(theme, for: AppSettings.appTheme)
        #expect(store.value(for: AppSettings.appTheme) == theme)
    }

    @Test(arguments: AppearancePreference.allCases)
    func roundTripsEveryAppearance(appearance: AppearancePreference) {
        store.set(appearance, for: AppSettings.appearance)
        #expect(store.value(for: AppSettings.appearance) == appearance)
    }

    @Test func roundTripsEveryTerminalThemeChoice() {
        let choices = [TerminalThemeChoice.matchAppTheme] + ThemeID.allCases.map(TerminalThemeChoice.theme)
        for choice in choices {
            store.set(choice, for: AppSettings.terminalTheme)
            #expect(store.value(for: AppSettings.terminalTheme) == choice)
        }
    }

    /// The stored encoding is a plain JSON string, stable across releases.
    @Test func storedEncodingIsAPlainString() throws {
        store.set(.highContrast, for: AppSettings.appTheme)
        store.set(.dark, for: AppSettings.appearance)
        store.set(.theme(.paper), for: AppSettings.terminalTheme)
        #expect(try storedString(AppSettings.appTheme.name) == "\"highContrast\"")
        #expect(try storedString(AppSettings.appearance.name) == "\"dark\"")
        #expect(try storedString(AppSettings.terminalTheme.name) == "\"paper\"")
        store.set(.matchAppTheme, for: AppSettings.terminalTheme)
        #expect(try storedString(AppSettings.terminalTheme.name) == "\"matchAppTheme\"")
    }

    @Test func unknownStoredValuesDecodeToTheDefaults() {
        defaults.set(Data("\"solarized\"".utf8), forKey: AppSettings.appTheme.name)
        defaults.set(Data("\"sepia\"".utf8), forKey: AppSettings.appearance.name)
        defaults.set(Data("\"solarized\"".utf8), forKey: AppSettings.terminalTheme.name)
        #expect(store.value(for: AppSettings.appTheme) == .kiteSky)
        #expect(store.value(for: AppSettings.appearance) == .system)
        #expect(store.value(for: AppSettings.terminalTheme) == .matchAppTheme)
    }

    @Test func malformedStoredValuesDecodeToTheDefaults() {
        defaults.set(Data("{\"theme\":1}".utf8), forKey: AppSettings.terminalTheme.name)
        defaults.set(Data("42".utf8), forKey: AppSettings.appTheme.name)
        #expect(store.value(for: AppSettings.terminalTheme) == .matchAppTheme)
        #expect(store.value(for: AppSettings.appTheme) == .kiteSky)
    }

    @Test func terminalChoiceResolvesAgainstTheAppTheme() {
        #expect(TerminalThemeChoice.matchAppTheme.resolved(appTheme: .fern) == .fern)
        #expect(TerminalThemeChoice.theme(.dusk).resolved(appTheme: .fern) == .dusk)
    }

    @Test func matchAppThemeStorageValueIsNoThemeID() {
        #expect(ThemeID(rawValue: TerminalThemeChoice.matchAppThemeStorageValue) == nil)
    }

    private func storedString(_ key: String) throws -> String {
        let data = try #require(defaults.data(forKey: key))
        return try #require(String(data: data, encoding: .utf8))
    }
}
