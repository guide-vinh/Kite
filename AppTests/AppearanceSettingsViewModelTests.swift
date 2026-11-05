import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The shared appearance settings model: reads the store once, writes every change through, clamps the font size,
/// resolves the terminal theme and applies the appearance app-wide through the injected applier.
@MainActor
struct AppearanceSettingsViewModelTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "AppearanceSettingsViewModelTests")

    @Test func emptyStoreGivesTheDefaults() {
        let model = AppearanceSettingsViewModel(store: FakeSettingsStore(), appearanceApplier: FakeAppearanceApplier())
        #expect(model.appTheme == AppSettings.appTheme.defaultValue)
        #expect(model.appTheme == .kiteSky)
        #expect(model.appearance == .system)
        #expect(model.terminalTheme == .matchAppTheme)
        #expect(model.terminalFontName == nil)
        #expect(model.terminalFontSize == AppSettings.terminalFontSize.defaultValue)
        #expect(model.usesTransparency)
        #expect(AppSettings.usesTransparency.defaultValue)
    }

    /// Settings > Appearance > Transparency (spec §15 Q2): default on; off is stored and read back by the next launch.
    @Test func transparencySettingPersists() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(model.usesTransparency)
        model.usesTransparency = false
        #expect(store.value(for: AppSettings.usesTransparency) == false)
        let reopened = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(!reopened.usesTransparency)
    }

    /// Settings > Appearance > Show path bar (the editor breadcrumb): default on; off is stored and read back.
    @Test func pathBarSettingPersists() throws {
        #expect(AppSettings.showsPathBar.defaultValue)
        #expect(AppSettings.showsPathBar.name == "editor.showsPathBar")
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(model.showsPathBar)
        model.showsPathBar = false
        #expect(store.value(for: AppSettings.showsPathBar) == false)
        let reopened = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(!reopened.showsPathBar)
    }

    @Test func readsTheStoredValuesAtInit() {
        let store = FakeSettingsStore()
        store.set(.dusk, for: AppSettings.appTheme)
        store.set(.dark, for: AppSettings.appearance)
        store.set(.theme(.paper), for: AppSettings.terminalTheme)
        store.set("Menlo", for: AppSettings.terminalFontName)
        store.set(15, for: AppSettings.terminalFontSize)
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(model.appTheme == .dusk)
        #expect(model.appearance == .dark)
        #expect(model.terminalTheme == .theme(.paper))
        #expect(model.terminalFontName == "Menlo")
        #expect(model.terminalFontSize == 15)
    }

    /// Every change is written through to the real `UserDefaults` store and read back by a new model (next launch).
    @Test func everyChangePersistsAcrossInstances() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        model.appTheme = .fern
        model.appearance = .light
        model.terminalTheme = .theme(.highContrast)
        model.terminalFontName = "Menlo"
        model.terminalFontSize = 16

        let reopened = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(reopened.appTheme == .fern)
        #expect(reopened.appearance == .light)
        #expect(reopened.terminalTheme == .theme(.highContrast))
        #expect(reopened.terminalFontName == "Menlo")
        #expect(reopened.terminalFontSize == 16)

        model.terminalFontName = nil
        model.terminalTheme = .matchAppTheme
        #expect(store.value(for: AppSettings.terminalFontName) == nil)
        #expect(store.value(for: AppSettings.terminalTheme) == .matchAppTheme)
    }

    @Test func fontSizeIsClampedWhenSetAndWhenRead() {
        let store = FakeSettingsStore()
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        model.terminalFontSize = Limits.maxCodeFontSize + 10
        #expect(model.terminalFontSize == Limits.maxCodeFontSize)
        #expect(store.value(for: AppSettings.terminalFontSize) == Limits.maxCodeFontSize)
        model.terminalFontSize = Limits.minCodeFontSize - 1
        #expect(model.terminalFontSize == Limits.minCodeFontSize)
        #expect(store.value(for: AppSettings.terminalFontSize) == Limits.minCodeFontSize)

        store.set(Limits.maxCodeFontSize * 4, for: AppSettings.terminalFontSize)
        let reopened = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        #expect(reopened.terminalFontSize == Limits.maxCodeFontSize)
        #expect(Limits.minCodeFontSize < AppSettings.terminalFontSize.defaultValue)
        #expect(AppSettings.terminalFontSize.defaultValue < Limits.maxCodeFontSize)
    }

    @Test func effectiveTerminalThemeMatchesTheAppThemeOrTheChosenOne() {
        let model = AppearanceSettingsViewModel(store: FakeSettingsStore(), appearanceApplier: FakeAppearanceApplier())
        model.appTheme = .graphite
        #expect(model.effectiveTerminalTheme == .graphite)
        model.terminalTheme = .theme(.dusk)
        #expect(model.effectiveTerminalTheme == .dusk)
        model.appTheme = .paper
        #expect(model.effectiveTerminalTheme == .dusk)
        model.terminalTheme = .matchAppTheme
        #expect(model.effectiveTerminalTheme == .paper)
    }

    @Test func noFontNameResolvesToTheMonospacedSystemFont() {
        let model = AppearanceSettingsViewModel(store: FakeSettingsStore(), appearanceApplier: FakeAppearanceApplier())
        model.terminalFontSize = 14
        #expect(model.resolvedTerminalFontName == TerminalConfigurationFactory.systemMonospacedFontName(size: 14))
        model.terminalFontName = "Menlo"
        #expect(model.resolvedTerminalFontName == "Menlo")
    }

    /// The stored appearance is applied at launch (init), then every change is applied at once.
    @Test func appearanceIsAppliedAtLaunchAndOnEveryChange() {
        let store = FakeSettingsStore()
        store.set(.dark, for: AppSettings.appearance)
        let applier = FakeAppearanceApplier()
        let model = AppearanceSettingsViewModel(store: store, appearanceApplier: applier)
        #expect(applier.applied == [.dark])
        model.appearance = .light
        model.appearance = .system
        model.appearance = .dark
        #expect(applier.applied == [.dark, .light, .system, .dark])
    }

    @Test func appKitApplierMapsEachPreferenceToItsAppearance() {
        #expect(AppKitAppearanceApplier.appearance(for: .system) == nil)
        #expect(AppKitAppearanceApplier.appearance(for: .light)?.name == .aqua)
        #expect(AppKitAppearanceApplier.appearance(for: .dark)?.name == .darkAqua)
    }

    /// The composition root under tests must not change the test host's global appearance.
    @Test func compositionRootUnderTestLeavesTheAppAppearanceAlone() {
        let before = NSApplication.shared.appearance
        let environment = AppEnvironment(
            processEnvironment: [LaunchEnvironment.underTestKey: LaunchEnvironment.enabledValue]
        )
        environment.appearanceSettings.appearance = .dark
        environment.appearanceSettings.appearance = .light
        #expect(NSApplication.shared.appearance === before)
    }
}
