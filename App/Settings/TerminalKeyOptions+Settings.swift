import CoreKit
import TerminalKit

extension TerminalKeyOptions {
    /// The key options stored in Settings (`terminal.optionAsMeta`, `terminal.scrollToBottomOnInput`).
    convenience init(store: any SettingsStore) {
        self.init(
            optionAsMeta: store.value(for: AppSettings.terminalOptionAsMeta),
            scrollsToBottomOnInput: store.value(for: AppSettings.terminalScrollToBottomOnInput)
        )
    }
}
