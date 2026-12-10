import CoreKit
import Foundation
import Observation

/// Settings > Shell, Behaviour section: Shift-Return as a new line (`terminal.shiftReturnSendsNewline`), copy on
/// select (`terminal.copiesOnSelect`), a plain click on an image path (`terminal.opensImagePathsOnClick`), secure
/// input at password prompts (`terminal.secureInputAtPasswordPrompts`, applied at once through `onSecureInputChange`),
/// ⌘V of an image into AI agents (`terminal.pastesImagesIntoAgents`) and the folder of new tabs
/// (`terminal.newTabFolder`). Each change is written to the store at once; terminal views read the switches at each
/// key, click, selection or paste (so open tabs follow at once) and the panel reads the folder at each new tab.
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

    /// On: ⌘V with only an image sends ⌃V to Claude Code or Codex, and shows a hint elsewhere.
    var pastesImagesIntoAgents: Bool {
        didSet { store.set(pastesImagesIntoAgents, for: AppSettings.terminalPastesImagesIntoAgents) }
    }

    /// On: a plain click on a printed image path opens it; off: only ⌘-click does.
    var opensImagePathsOnClick: Bool {
        didSet { store.set(opensImagePathsOnClick, for: AppSettings.terminalOpensImagePathsOnClick) }
    }

    /// On: a plain click on a printed folder path opens it in Finder; off: only ⌘-click does.
    var opensFolderPathsOnClick: Bool {
        didSet { store.set(opensFolderPathsOnClick, for: AppSettings.terminalOpensFolderPathsOnClick) }
    }

    /// On: secure input while the focused terminal is at a password prompt (FR-TERM-88).
    var secureInputAtPasswordPrompts: Bool {
        didSet {
            store.set(secureInputAtPasswordPrompts, for: AppSettings.terminalSecureInputAtPasswordPrompts)
            onSecureInputChange?()
        }
    }

    /// Called after `secureInputAtPasswordPrompts` changed (the composition root: the coordinator applies it at once).
    @ObservationIgnored var onSecureInputChange: (@MainActor () -> Void)?

    /// Where ⌘T and "+" start the new tab's shell.
    var newTabFolder: TerminalNewTabFolder {
        didSet { store.set(newTabFolder, for: AppSettings.terminalNewTabFolder) }
    }

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        shiftReturnSendsNewline = store.value(for: AppSettings.terminalShiftReturnSendsNewline)
        copiesOnSelect = store.value(for: AppSettings.terminalCopiesOnSelect)
        pastesImagesIntoAgents = store.value(for: AppSettings.terminalPastesImagesIntoAgents)
        opensImagePathsOnClick = store.value(for: AppSettings.terminalOpensImagePathsOnClick)
        opensFolderPathsOnClick = store.value(for: AppSettings.terminalOpensFolderPathsOnClick)
        newTabFolder = store.value(for: AppSettings.terminalNewTabFolder)
        secureInputAtPasswordPrompts = store.value(for: AppSettings.terminalSecureInputAtPasswordPrompts)
    }

    /// The choices of the New tabs open in control, in display order.
    var newTabFolderChoices: [TerminalNewTabFolder] {
        TerminalNewTabFolder.allCases
    }
}
