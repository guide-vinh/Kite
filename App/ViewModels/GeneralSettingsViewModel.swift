import CoreKit
import Foundation
import Observation

/// Settings > General: the file tree defaults new project windows start with (`fileTree.showHiddenFiles`,
/// `fileTree.respectGitignore`) and whether a single click opens the editor's preview tab
/// (`editor.usesPreviewTab`, read by every window at each open). Each window keeps its own tree toggles in its View
/// Options, and those also write these defaults, so `refresh()` re-reads the store whenever the tab appears. Also holds
/// the text of the AI Session field (`terminal.aiSessionCommand`) and where opened projects go
/// (`projects.openTarget`, read at each open), whether terminal tabs are restored (`terminal.restoresTabs`) and
/// whether new tabs get shell integration (`terminal.shellIntegration`) and whether their commands are remembered
/// (`terminal.commandHistory`).
@MainActor
@Observable
final class GeneralSettingsViewModel {
    var showHiddenFiles: Bool {
        didSet { store.set(showHiddenFiles, for: AppSettings.showHiddenFiles) }
    }

    var respectGitignore: Bool {
        didSet { store.set(respectGitignore, for: AppSettings.respectGitignore) }
    }

    var usesPreviewTab: Bool {
        didSet { store.set(usesPreviewTab, for: AppSettings.editorUsesPreviewTab) }
    }

    /// Whether a project's terminal tabs come back when it opens again (`terminal.restoresTabs`, read at each open
    /// and each tab change, FR-TERM-18).
    var restoresTerminalTabs: Bool {
        didSet { store.set(restoresTerminalTabs, for: AppSettings.restoresTerminalTabs) }
    }

    /// Whether a restored tab also shows the output it had (`terminal.restoresScrollback`, read at each project close
    /// and quit, FR-TERM-25). Shown disabled while `restoresTerminalTabs` is off.
    var restoresTerminalOutput: Bool {
        didSet { store.set(restoresTerminalOutput, for: AppSettings.terminalRestoresScrollback) }
    }

    /// The Restore terminal output footnote's line count (`Limits.maxRestoredScrollbackLines`), formatted for `locale`.
    func restoredOutputLineCount(locale: Locale) -> String {
        Limits.maxRestoredScrollbackLines.formatted(.number.locale(locale))
    }

    /// Whether new terminal tabs start zsh with shell integration (`terminal.shellIntegration`, read at each new tab,
    /// FR-TERM-19).
    var shellIntegration: Bool {
        didSet { store.set(shellIntegration, for: AppSettings.terminalShellIntegration) }
    }

    /// Whether the terminals' commands are remembered per project (`terminal.commandHistory`, read at each command,
    /// FR-TERM-20). Off keeps what is saved.
    var commandHistory: Bool {
        didSet { store.set(commandHistory, for: AppSettings.terminalCommandHistory) }
    }

    /// Where an opened project goes: the current project window (default) or a window of its own.
    var projectOpenTarget: ProjectOpenTarget {
        didSet { store.set(projectOpenTarget, for: AppSettings.projectOpenTarget) }
    }

    /// The text of the AI Session field. Every valid edit is stored as typed (empty means the default command); an
    /// invalid one is shown as an error and the last valid value stays in effect.
    var aiSessionCommand: String {
        didSet { applyAISessionCommand() }
    }

    /// Why `aiSessionCommand` cannot be used; shown under the field.
    private(set) var aiSessionCommandError: String?

    @ObservationIgnored private let store: any SettingsStore

    init(store: any SettingsStore) {
        self.store = store
        let command = store.value(for: AppSettings.aiSessionCommand)
        aiSessionCommand = command
        aiSessionCommandError = Self.validationError(of: command)
        showHiddenFiles = store.value(for: AppSettings.showHiddenFiles)
        respectGitignore = store.value(for: AppSettings.respectGitignore)
        usesPreviewTab = store.value(for: AppSettings.editorUsesPreviewTab)
        projectOpenTarget = store.value(for: AppSettings.projectOpenTarget)
        restoresTerminalTabs = store.value(for: AppSettings.restoresTerminalTabs)
        restoresTerminalOutput = store.value(for: AppSettings.terminalRestoresScrollback)
        shellIntegration = store.value(for: AppSettings.terminalShellIntegration)
        commandHistory = store.value(for: AppSettings.terminalCommandHistory)
    }

    /// Re-reads the defaults (a window's View Options may have changed the tree's). A changed value is written back
    /// unchanged by its `didSet`, which is harmless.
    func refresh() {
        let hidden = store.value(for: AppSettings.showHiddenFiles)
        let gitignore = store.value(for: AppSettings.respectGitignore)
        if hidden != showHiddenFiles {
            showHiddenFiles = hidden
        }
        if gitignore != respectGitignore {
            respectGitignore = gitignore
        }
        let previewTab = store.value(for: AppSettings.editorUsesPreviewTab)
        if previewTab != usesPreviewTab {
            usesPreviewTab = previewTab
        }
        let command = store.value(for: AppSettings.aiSessionCommand)
        if command != aiSessionCommand {
            aiSessionCommand = command
        }
    }

    private func applyAISessionCommand() {
        aiSessionCommandError = Self.validationError(of: aiSessionCommand)
        guard aiSessionCommandError == nil else {
            return // The stored value is untouched: the last valid command stays in effect.
        }
        store.set(aiSessionCommand, for: AppSettings.aiSessionCommand)
    }

    private static func validationError(of value: String) -> String? {
        do {
            _ = try AISessionCommand(settingsValue: value)
            return nil
        } catch {
            return error.errorDescription
        }
    }
}
