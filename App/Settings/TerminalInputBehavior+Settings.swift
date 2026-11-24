import CoreKit
import TerminalKit

extension TerminalInputBehavior {
    /// The input conveniences stored in Settings (`terminal.shiftReturnSendsNewline`, `terminal.copiesOnSelect`,
    /// `terminal.pastesImagesIntoAgents`).
    init(store: any SettingsStore) {
        self.init(
            shiftReturnSendsNewline: store.value(for: AppSettings.terminalShiftReturnSendsNewline),
            copiesOnSelect: store.value(for: AppSettings.terminalCopiesOnSelect),
            pastesImagesIntoAgents: store.value(for: AppSettings.terminalPastesImagesIntoAgents)
        )
    }
}
