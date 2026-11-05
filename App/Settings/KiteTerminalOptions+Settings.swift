import CoreKit
import TerminalKit

extension KiteTerminalOptions {
    /// The Kite terminal options stored in Settings (`terminal.optionAsMeta`, `terminal.scrollbackLines`,
    /// `terminal.scrollToBottomOnInput`); the scrollback is clamped to `scrollbackLineRange` by `init`.
    init(store: any SettingsStore) {
        self.init(
            optionAsMeta: store.value(for: AppSettings.terminalOptionAsMeta),
            scrollbackLines: store.value(for: AppSettings.terminalScrollbackLines),
            scrollsToBottomOnInput: store.value(for: AppSettings.terminalScrollToBottomOnInput)
        )
    }
}
