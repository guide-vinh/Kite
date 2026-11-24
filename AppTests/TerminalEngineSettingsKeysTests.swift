import CoreKit
import Foundation
@testable import Kite
import os
import TerminalKit
import Testing

/// The three Kite terminal settings keys (T10 Round B): defaults (SwiftTerm stays the default engine), stored values
/// round-trip, an undecodable stored value reads as the default, and the Kite options read from them are clamped.
struct TerminalEngineSettingsKeysTests {
    private let store = FakeSettingsStore()

    @Test func defaultEngineIsSwiftTerm() {
        #expect(AppSettings.terminalEngine.name == "terminal.engine")
        #expect(AppSettings.terminalEngine.defaultValue == .swiftTerm)
        #expect(store.value(for: AppSettings.terminalEngine) == .swiftTerm)
    }

    @Test func kiteOptionDefaultsAreTerminalKits() {
        #expect(AppSettings.terminalOptionAsMeta.name == "terminal.optionAsMeta")
        #expect(AppSettings.terminalOptionAsMeta.defaultValue == .left)
        #expect(AppSettings.terminalScrollbackLines.name == "terminal.scrollbackLines")
        // The Settings default (20,000, DECISIONS 2026-11-16) differs from TerminalKit's own engine default.
        #expect(AppSettings.terminalScrollbackLines.defaultValue == Limits.defaultScrollbackLines)
        #expect(KiteTerminalOptions(store: store) ==
            KiteTerminalOptions(scrollbackLines: Limits.defaultScrollbackLines))
    }

    /// T12w C: `terminal.scrollToBottomOnInput`, on by default, read into the Kite options.
    @Test func scrollToBottomOnInputKeyDefaultsOnAndReachesTheOptions() {
        #expect(AppSettings.terminalScrollToBottomOnInput.name == "terminal.scrollToBottomOnInput")
        #expect(AppSettings.terminalScrollToBottomOnInput.defaultValue == true)
        #expect(KiteTerminalOptions(store: store).scrollsToBottomOnInput == true)
        store.set(false, for: AppSettings.terminalScrollToBottomOnInput)
        #expect(KiteTerminalOptions(store: store).scrollsToBottomOnInput == false)
        store.set(true, for: AppSettings.terminalScrollToBottomOnInput)
        #expect(KiteTerminalOptions(store: store).scrollsToBottomOnInput == true)
    }

    @Test(arguments: TerminalEngineChoice.allCases)
    func engineRoundTrips(engine: TerminalEngineChoice) {
        store.set(engine, for: AppSettings.terminalEngine)
        #expect(store.value(for: AppSettings.terminalEngine) == engine)
    }

    @Test(arguments: KiteOptionAsMeta.allCases)
    func optionAsMetaRoundTrips(choice: KiteOptionAsMeta) {
        store.set(choice, for: AppSettings.terminalOptionAsMeta)
        #expect(store.value(for: AppSettings.terminalOptionAsMeta) == choice)
        #expect(KiteTerminalOptions(store: store).optionAsMeta == choice)
    }

    @Test func scrollbackRoundTripsAndIsClampedWhenRead() throws {
        let range = KiteTerminalOptions.scrollbackLineRange
        let inside = range.lowerBound + 1
        try #require(range.contains(inside) && inside != Limits.defaultScrollbackLines)
        store.set(inside, for: AppSettings.terminalScrollbackLines)
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == inside)
        #expect(KiteTerminalOptions(store: store).scrollbackLines == inside)

        store.set(range.upperBound + 1, for: AppSettings.terminalScrollbackLines)
        #expect(KiteTerminalOptions(store: store).scrollbackLines == range.upperBound)
        store.set(range.lowerBound - 1, for: AppSettings.terminalScrollbackLines)
        #expect(KiteTerminalOptions(store: store).scrollbackLines == range.lowerBound)
    }

    /// A value of the wrong type under each key (e.g. written by another build) reads as the key's default.
    @Test func undecodableStoredValuesReadAsTheDefaults() {
        for name in ["terminal.engine", "terminal.optionAsMeta"] {
            store.set("not-a-choice", for: SettingsKey<String>(name: name, defaultValue: ""))
        }
        store.set("lots", for: SettingsKey<String>(name: "terminal.scrollbackLines", defaultValue: ""))
        #expect(store.value(for: AppSettings.terminalEngine) == .swiftTerm)
        #expect(store.value(for: AppSettings.terminalOptionAsMeta) == .left)
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == Limits.defaultScrollbackLines)
    }

    /// The real store (UserDefaults, temporary suite) decodes the same way.
    @Test func userDefaultsStoreRoundTripsTheEngine() throws {
        let suite = try TemporaryDefaultsSuite()
        defer { suite.remove() }
        let real = UserDefaultsSettingsStore(
            defaults: suite.defaults,
            logger: Logger(subsystem: "kite.tests", category: "TerminalEngineSettingsKeysTests")
        )
        #expect(real.value(for: AppSettings.terminalEngine) == .swiftTerm)
        real.set(.kite, for: AppSettings.terminalEngine)
        #expect(real.value(for: AppSettings.terminalEngine) == .kite)
    }
}
