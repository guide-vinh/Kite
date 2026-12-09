import CoreKit
import Foundation
import Observation
import TerminalKit

/// Settings > Terminal, Kite terminal section: the Option-as-Meta choice (`terminal.optionAsMeta`), the scrollback
/// length (`terminal.scrollbackLines`) and scroll to bottom on input (`terminal.scrollToBottomOnInput`). Each change is
/// written to the store at once; the terminal provider reads the store at each new tab. Open tabs follow the scrollback
/// length through `scrollback`, and Option as Meta and scroll to bottom on input through `keyOptions` (AUDIT3 ST11).
@MainActor
@Observable
final class TerminalEngineSettingsViewModel {
    var optionAsMeta: KiteOptionAsMeta {
        didSet {
            store.set(optionAsMeta, for: AppSettings.terminalOptionAsMeta)
            keyOptions?.optionAsMeta = optionAsMeta
        }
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
        didSet {
            store.set(scrollsToBottomOnInput, for: AppSettings.terminalScrollToBottomOnInput)
            keyOptions?.scrollsToBottomOnInput = scrollsToBottomOnInput
        }
    }

    @ObservationIgnored private let store: any SettingsStore
    /// The length open tabs follow (shared with the session provider); `nil` in tests that do not need it.
    @ObservationIgnored private let scrollback: TerminalScrollbackLength?
    /// The key options open tabs read (shared with the session provider); `nil` in tests that do not need it.
    @ObservationIgnored private let keyOptions: TerminalKeyOptions?

    init(store: any SettingsStore, scrollback: TerminalScrollbackLength? = nil, keyOptions: TerminalKeyOptions? = nil) {
        self.store = store
        self.scrollback = scrollback
        self.keyOptions = keyOptions
        optionAsMeta = store.value(for: AppSettings.terminalOptionAsMeta)
        scrollbackLines = Self.clamped(store.value(for: AppSettings.terminalScrollbackLines))
        scrollsToBottomOnInput = store.value(for: AppSettings.terminalScrollToBottomOnInput)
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
