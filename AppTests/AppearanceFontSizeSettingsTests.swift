import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The editor font size and the sidebar text size in the shared settings model: persisted through the typed store,
/// clamped, the editor size migrated from the terminal size, and View > Bigger / Smaller / Actual Size with the menu
/// enablement they drive.
@MainActor
struct AppearanceFontSizeSettingsTests {
    private static let logger = Logger(subsystem: "kite.tests", category: "AppearanceFontSizeSettingsTests")

    private func makeModel(_ store: some SettingsStore = FakeSettingsStore()) -> AppearanceSettingsViewModel {
        AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
    }

    @Test func defaults() {
        let model = makeModel()
        #expect(model.editorFontSize == Layout.editorDefaultFontSize)
        #expect(model.sidebarTextSize == .medium)
        #expect(AppSettings.editorFontSize.defaultValue == nil)
        #expect(AppSettings.sidebarTextSize.defaultValue == .medium)
    }

    /// Both values written through to a real `UserDefaults` store come back in a new model (next launch).
    @Test func editorAndSidebarSizesRoundTrip() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let store = UserDefaultsSettingsStore(defaults: suite.defaults, logger: Self.logger)
        let first = makeModel(store)
        first.editorFontSize = 17.5
        first.sidebarTextSize = .large

        let reopened = makeModel(store)
        #expect(reopened.editorFontSize == 17.5)
        #expect(reopened.sidebarTextSize == .large)
        #expect(store.value(for: AppSettings.editorFontSize) == 17.5)
        #expect(store.value(for: AppSettings.sidebarTextSize) == .large)

        reopened.sidebarTextSize = .small
        #expect(makeModel(store).sidebarTextSize == .small)
    }

    /// Before the editor size was first edited, the editor reads the stored terminal size (no visible change for an
    /// existing user); nothing is written until it is edited.
    @Test func editorSizeFollowsTheStoredTerminalSizeUntilFirstEdited() {
        let store = FakeSettingsStore()
        store.set(15, for: AppSettings.terminalFontSize)
        let model = makeModel(store)
        #expect(model.editorFontSize == 15)
        #expect(!store.hasValue(for: AppSettings.editorFontSize))

        model.editorFontSize = 11
        #expect(store.value(for: AppSettings.editorFontSize) == 11)
        model.terminalFontSize = 20
        #expect(makeModel(store).editorFontSize == 11, "an edited editor size no longer follows the terminal")
    }

    @Test func storedOutOfRangeSizesAreClamped() {
        let store = FakeSettingsStore()
        store.set(Limits.maxCodeFontSize * 3, for: AppSettings.editorFontSize)
        #expect(makeModel(store).editorFontSize == Limits.maxCodeFontSize)
        store.set(Limits.minCodeFontSize / 2, for: AppSettings.editorFontSize)
        #expect(makeModel(store).editorFontSize == Limits.minCodeFontSize)

        let migrating = FakeSettingsStore()
        migrating.set(Limits.maxCodeFontSize + 5, for: AppSettings.terminalFontSize)
        #expect(makeModel(migrating).editorFontSize == Limits.maxCodeFontSize)

        let model = makeModel()
        model.editorFontSize = Limits.maxCodeFontSize + 1
        #expect(model.editorFontSize == Limits.maxCodeFontSize)
        model.editorFontSize = Limits.minCodeFontSize - 1
        #expect(model.editorFontSize == Limits.minCodeFontSize)
    }

    @Test func biggerSmallerAndActualSizeMoveBothSizesAndPersist() {
        let store = FakeSettingsStore()
        let model = makeModel(store)
        model.editorFontSize = 14
        model.terminalFontSize = 12

        model.makeCodeFontBigger()
        #expect(model.codeFontSizes == CodeFontSizes(editor: 15, terminal: 13))
        model.makeCodeFontSmaller()
        model.makeCodeFontSmaller()
        #expect(model.codeFontSizes == CodeFontSizes(editor: 13, terminal: 11))
        #expect(store.value(for: AppSettings.editorFontSize) == 13)
        #expect(store.value(for: AppSettings.terminalFontSize) == 11)

        model.resetCodeFontSize()
        #expect(model.editorFontSize == Layout.editorDefaultFontSize)
        #expect(model.terminalFontSize == Layout.terminalDefaultFontSize)
        #expect(store.value(for: AppSettings.editorFontSize) == Layout.editorDefaultFontSize)
    }

    /// The View menu's enablement source: Bigger off at the max, Smaller off at the min, Actual Size off at the
    /// defaults; the actions do nothing where their item is disabled.
    @Test func menuEnablementAtTheLimitsAndTheDefaults() {
        let model = makeModel()
        #expect(model.isCodeFontActualSize)
        #expect(model.canMakeCodeFontBigger)
        #expect(model.canMakeCodeFontSmaller)

        model.terminalFontSize = Limits.maxCodeFontSize
        #expect(!model.canMakeCodeFontBigger)
        #expect(model.canMakeCodeFontSmaller)
        #expect(!model.isCodeFontActualSize)
        let atMax = model.codeFontSizes
        model.makeCodeFontBigger()
        #expect(model.codeFontSizes == atMax)

        model.codeFontSizes = CodeFontSizes(editor: Limits.minCodeFontSize, terminal: Limits.minCodeFontSize)
        #expect(model.canMakeCodeFontBigger)
        #expect(!model.canMakeCodeFontSmaller)
        model.makeCodeFontSmaller()
        #expect(model.codeFontSizes == CodeFontSizes(editor: Limits.minCodeFontSize, terminal: Limits.minCodeFontSize))

        model.resetCodeFontSize()
        #expect(model.isCodeFontActualSize)
    }

    @Test func editorSizeTextIsLocalized() {
        let model = makeModel()
        model.editorFontSize = 12.5
        #expect(model.editorFontSizeText(locale: Locale(identifier: "en")) == "12.5")
        #expect(model.editorFontSizeText(locale: Locale(identifier: "vi")) == "12,5")
        model.editorFontSize = 13
        #expect(model.editorFontSizeText(locale: Locale(identifier: "en")) == "13")
    }
}
