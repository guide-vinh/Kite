import CoreKit
import TerminalKit

extension TerminalInputBehavior {
    /// The input conveniences stored in Settings (`terminal.shiftReturnSendsNewline`, `terminal.copiesOnSelect`).
    init(store: any SettingsStore) {
        self.init(
            shiftReturnSendsNewline: store.value(for: AppSettings.terminalShiftReturnSendsNewline),
            copiesOnSelect: store.value(for: AppSettings.terminalCopiesOnSelect)
        )
    }
}
