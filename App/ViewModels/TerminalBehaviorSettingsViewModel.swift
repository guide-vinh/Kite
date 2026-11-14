import CoreKit
import Foundation
import Observation

/// Settings > Terminal, Behaviour section: Shift-Return as a new line (`terminal.shiftReturnSendsNewline`), copy on
/// select (`terminal.copiesOnSelect`) and the folder of new tabs (`terminal.newTabFolder`). Each change is written to
/// the store at once; terminal views read the first two at each key or selection (so open tabs follow at once) and
/// the panel reads the third at each new tab.
@MainActor
@Observable
final class TerminalBehaviorSettingsViewModel {
    /// On: Shift-Return sends ESC CR (a new line in Claude Code's prompt); off: a plain Return.
    var shiftReturnSendsNewline: Bool {
        didSet { store.set(shiftReturnSendsNewline, for: AppSettings.terminalShiftReturnSendsNewline) }
    }

    /// On: finishing a mouse selection copies it.
    var copiesOnSelect: Bool {
        didSet { store.set(copiesOnSelect, for: AppSettings.terminalCopiesOnSelect) }
    }

    /// Where ⌘T and "+" start the new tab's shell.
    var newTabFolder: TerminalNewTabFolder {
        didSet { store.set(newTabFolder, for: AppSettings.terminalNewTabFolder) }
    }

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        shiftReturnSendsNewline = store.value(for: AppSettings.terminalShiftReturnSendsNewline)
        copiesOnSelect = store.value(for: AppSettings.terminalCopiesOnSelect)
        newTabFolder = store.value(for: AppSettings.terminalNewTabFolder)
    }

    /// The choices of the New tabs open in control, in display order.
    var newTabFolderChoices: [TerminalNewTabFolder] {
        TerminalNewTabFolder.allCases
    }
}
