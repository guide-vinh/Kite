import CoreKit
import TerminalKit

extension TerminalInputBehavior {
    /// The input conveniences stored in Settings (`terminal.shiftReturnSendsNewline`, `terminal.copiesOnSelect`,
    /// `terminal.pastesImagesIntoAgents`, `terminal.opensImagePathsOnClick`, `terminal.opensFolderPathsOnClick`).
    init(store: any SettingsStore) {
        self.init(
            shiftReturnSendsNewline: store.value(for: AppSettings.terminalShiftReturnSendsNewline),
            copiesOnSelect: store.value(for: AppSettings.terminalCopiesOnSelect),
            pastesImagesIntoAgents: store.value(for: AppSettings.terminalPastesImagesIntoAgents),
            opensImagePathsOnClick: store.value(for: AppSettings.terminalOpensImagePathsOnClick),
            opensFolderPathsOnClick: store.value(for: AppSettings.terminalOpensFolderPathsOnClick)
        )
    }
}
