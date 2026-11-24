import CoreKit
import Foundation
import Observation
import TerminalKit

/// Settings > Terminal, Kite terminal section: the beta engine switch (`terminal.engine`), the Option-as-Meta choice
/// (`terminal.optionAsMeta`), the scrollback length (`terminal.scrollbackLines`) and scroll to bottom on input
/// (`terminal.scrollToBottomOnInput`). Each change is written to the store at once; the terminal provider reads the
/// store at each new tab, so running tabs keep their settings, except the scrollback length, which open SwiftTerm
/// tabs follow through `scrollback`.
@MainActor
@Observable
final class TerminalEngineSettingsViewModel {
    /// On: new tabs use Kite's own terminal; off: SwiftTerm (the default).
    var usesKiteTerminal: Bool {
        didSet { store.set(usesKiteTerminal ? .kite : .swiftTerm, for: AppSettings.terminalEngine) }
    }

    var optionAsMeta: KiteOptionAsMeta {
        didSet { store.set(optionAsMeta, for: AppSettings.terminalOptionAsMeta) }
    }

    /// Lines of scrollback, kept within `scrollbackRange` (a value outside it is clamped before it is stored).
    var scrollbackLines: Int {
        didSet {
            let clamped = Self.clamped(scrollbackLines)
            guard clamped == scrollbackLines else {
                scrollbackLines = clamped
                return
            }
            store.set(scrollbackLines, for: AppSettings.terminalScrollbackLines)
            scrollback?.lines = scrollbackLines
        }
    }

    /// On: typing scrolls a scrolled-up Kite terminal back to the bottom.
    var scrollsToBottomOnInput: Bool {
        didSet { store.set(scrollsToBottomOnInput, for: AppSettings.terminalScrollToBottomOnInput) }
    }

    @ObservationIgnored private let store: any SettingsStore
    /// The length open SwiftTerm tabs follow (shared with the session provider); `nil` in tests that do not need it.
    @ObservationIgnored private let scrollback: TerminalScrollbackLength?

    init(store: any SettingsStore, scrollback: TerminalScrollbackLength? = nil) {
        self.store = store
        self.scrollback = scrollback
        usesKiteTerminal = store.value(for: AppSettings.terminalEngine) == .kite
        optionAsMeta = store.value(for: AppSettings.terminalOptionAsMeta)
        scrollbackLines = Self.clamped(store.value(for: AppSettings.terminalScrollbackLines))
        scrollsToBottomOnInput = store.value(for: AppSettings.terminalScrollToBottomOnInput)
    }

    /// The Kite-terminal-only rows (Option as Meta, scroll to bottom on input) can be changed only while
    /// new tabs use the Kite terminal: running tabs keep their settings, so with SwiftTerm the rows would change
    /// nothing (UX2-35).
    var areKiteOnlySettingsEnabled: Bool {
        usesKiteTerminal
    }

    /// The choices of the Option-as-Meta picker, in menu order.
    var optionAsMetaChoices: [KiteOptionAsMeta] {
        KiteOptionAsMeta.allCases
    }

    /// The range of the scrollback stepper.
    var scrollbackRange: ClosedRange<Int> {
        KiteTerminalOptions.scrollbackLineRange
    }

    /// The scrollback as shown next to its stepper, grouped in `locale` (e.g. "10,000", "10.000").
    func scrollbackText(locale: Locale) -> String {
        scrollbackLines.formatted(.number.locale(locale))
    }

    /// `lines` within `KiteTerminalOptions.scrollbackLineRange` (TerminalKit's own clamping).
    private static func clamped(_ lines: Int) -> Int {
        KiteTerminalOptions(scrollbackLines: lines).scrollbackLines
    }
}
