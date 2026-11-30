import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// Settings > Terminal, Kite terminal section: starts from the store, each control writes only its key, the
/// scrollback stays in TerminalKit's range, reaches the shared length open SwiftTerm tabs follow, and the number is
/// shown in the user's locale.
@MainActor
struct TerminalEngineSettingsViewModelTests {
    private let store = FakeSettingsStore()

    @Test func startsFromTheDefaults() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        #expect(viewModel.usesKiteTerminal == true)
        #expect(viewModel.optionAsMeta == .left)
        #expect(viewModel.scrollbackLines == Limits.defaultScrollbackLines)
        #expect(viewModel.scrollbackRange == KiteTerminalOptions.scrollbackLineRange)
        #expect(viewModel.optionAsMetaChoices == [.off, .left, .right, .both])
        #expect(viewModel.scrollsToBottomOnInput == true)
    }

    /// UX2-35: the Kite-terminal-only rows are disabled while new tabs use SwiftTerm, and follow the engine switch.
    @Test func kiteOnlyRowsFollowTheEngine() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        #expect(viewModel.areKiteOnlySettingsEnabled)
        viewModel.usesKiteTerminal = false
        #expect(!viewModel.areKiteOnlySettingsEnabled)
        viewModel.usesKiteTerminal = true
        #expect(viewModel.areKiteOnlySettingsEnabled)
        store.set(.swiftTerm, for: AppSettings.terminalEngine)
        #expect(!TerminalEngineSettingsViewModel(store: store).areKiteOnlySettingsEnabled)
    }

    /// T12w C: the scroll-to-bottom switch starts from the store and writes only its key.
    @Test func scrollToBottomSwitchWritesItsKeyOnly() {
        store.set(false, for: AppSettings.terminalScrollToBottomOnInput)
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        #expect(viewModel.scrollsToBottomOnInput == false)
        viewModel.scrollsToBottomOnInput = true
        #expect(store.value(for: AppSettings.terminalScrollToBottomOnInput) == true)
        viewModel.scrollsToBottomOnInput = false
        #expect(store.value(for: AppSettings.terminalScrollToBottomOnInput) == false)
        #expect(KiteTerminalOptions(store: store).scrollsToBottomOnInput == false)
        #expect(!store.hasValue(for: AppSettings.terminalEngine))
        #expect(!store.hasValue(for: AppSettings.terminalOptionAsMeta))
        #expect(!store.hasValue(for: AppSettings.terminalScrollbackLines))
    }

    @Test func startsFromTheStoredValues() {
        let range = KiteTerminalOptions.scrollbackLineRange
        store.set(.kite, for: AppSettings.terminalEngine)
        store.set(.both, for: AppSettings.terminalOptionAsMeta)
        store.set(range.upperBound + 1, for: AppSettings.terminalScrollbackLines)
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        #expect(viewModel.usesKiteTerminal == true)
        #expect(viewModel.optionAsMeta == .both)
        #expect(viewModel.scrollbackLines == range.upperBound)
    }

    @Test func engineToggleWritesTheEngineKeyOnly() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        viewModel.usesKiteTerminal = true
        #expect(store.value(for: AppSettings.terminalEngine) == .kite)
        viewModel.usesKiteTerminal = false
        #expect(store.value(for: AppSettings.terminalEngine) == .swiftTerm)
        #expect(!store.hasValue(for: AppSettings.terminalOptionAsMeta))
        #expect(!store.hasValue(for: AppSettings.terminalScrollbackLines))
    }

    @Test func optionAsMetaPickerWritesItsKeyOnly() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        viewModel.optionAsMeta = .right
        #expect(store.value(for: AppSettings.terminalOptionAsMeta) == .right)
        #expect(!store.hasValue(for: AppSettings.terminalEngine))
        #expect(!store.hasValue(for: AppSettings.terminalScrollbackLines))
    }

    @Test func scrollbackWritesItsKeyClampedToTheRange() {
        let range = KiteTerminalOptions.scrollbackLineRange
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        let inside = range.lowerBound + Limits.scrollbackStepperStep
        viewModel.scrollbackLines = inside
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == inside)
        viewModel.scrollbackLines = range.upperBound + Limits.scrollbackStepperStep
        #expect(viewModel.scrollbackLines == range.upperBound)
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == range.upperBound)
        viewModel.scrollbackLines = range.lowerBound - 1
        #expect(viewModel.scrollbackLines == range.lowerBound)
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == range.lowerBound)
        #expect(!store.hasValue(for: AppSettings.terminalEngine))
    }

    @Test func scrollbackTextIsGroupedInTheLocale() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        viewModel.scrollbackLines = 12000
        #expect(viewModel.scrollbackText(locale: Locale(identifier: "en_US")) == "12,000")
        #expect(viewModel.scrollbackText(locale: Locale(identifier: "vi_VN")) == "12.000")
    }

    /// The options the Kite provider reads for the next tab are what the section wrote.
    @Test func writtenValuesAreTheNextKiteOptions() {
        let viewModel = TerminalEngineSettingsViewModel(store: store)
        viewModel.optionAsMeta = .off
        viewModel.scrollbackLines = KiteTerminalOptions.scrollbackLineRange.lowerBound
        #expect(KiteTerminalOptions(store: store) == KiteTerminalOptions(
            optionAsMeta: .off, scrollbackLines: KiteTerminalOptions.scrollbackLineRange.lowerBound
        ))
    }

    /// The scrollback default is 20,000 lines (DECISIONS 2026-11-16), and a change reaches the shared length that open
    /// SwiftTerm tabs follow, clamped as stored.
    @Test func scrollbackDefaultAndChangeReachTheSharedLength() {
        #expect(AppSettings.terminalScrollbackLines.defaultValue == 20000)
        let length = TerminalScrollbackLength(lines: store.value(for: AppSettings.terminalScrollbackLines))
        let viewModel = TerminalEngineSettingsViewModel(store: store, scrollback: length)
        #expect(length.lines == 20000)
        viewModel.scrollbackLines = 30000
        #expect(length.lines == 30000)
        #expect(store.value(for: AppSettings.terminalScrollbackLines) == 30000)
        viewModel.scrollbackLines = KiteTerminalOptions.scrollbackLineRange.upperBound + 1
        #expect(length.lines == KiteTerminalOptions.scrollbackLineRange.upperBound)
    }
}
