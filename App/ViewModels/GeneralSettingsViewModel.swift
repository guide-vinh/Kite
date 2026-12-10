import CoreKit
import Foundation
import Observation

/// Settings > General: the file tree defaults new project windows start with (`fileTree.showHiddenFiles`,
/// `fileTree.respectGitignore`) and whether a single click opens the editor's preview tab
/// (`editor.usesPreviewTab`, read by every window at each open). Each window keeps its own tree toggles in its View
/// Options, and those also write these defaults, so `refresh()` re-reads the store whenever the tab appears. Also holds
/// the text of the AI Session field (`terminal.aiSessionCommand`), the default agent (`terminal.aiDefaultAgent`) and
/// where opened projects go
/// (`projects.openTarget`, read at each open), whether terminal tabs are restored (`terminal.restoresTabs`) and
/// whether new tabs get shell integration (`terminal.shellIntegration`) and whether their commands are remembered
/// (`terminal.commandHistory`). The AI agents group also shows the coordinator's hub folder
/// (`terminal.aiCoordinatorFolder`) and whether Claude Code sessions are named after the project
/// (`terminal.aiNamesClaudeSessions`, step 52; `+Coordinator`).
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

    /// What the Restore terminal output switch shows (UX2-38): off while `restoresTerminalTabs` is off, because no
    /// output is restored then; the stored choice is kept and comes back with the tabs. Setting it stores the choice.
    var showsTerminalOutputRestored: Bool {
        get { restoresTerminalTabs && restoresTerminalOutput }
        set { restoresTerminalOutput = newValue }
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

    /// Why shell integration is not available in this app run although the switch is on: the install's readable
    /// error, shown under the switch (S2) in the view's language; `nil` when it installed (or the switch is off).
    /// Re-read by `refresh()`.
    private(set) var shellIntegrationError: ShellIntegrationError?

    /// Whether the terminals' commands are remembered per project (`terminal.commandHistory`, read at each command,
    /// FR-TERM-20). Off keeps what is saved.
    var commandHistory: Bool {
        didSet { store.set(commandHistory, for: AppSettings.terminalCommandHistory) }
    }

    /// Whether the rail shows the projects' own app icons (`projectRail.showsProjectIcons`); a change reaches every
    /// window at once (`onShowsProjectIconsChange`).
    var showsProjectIcons: Bool {
        didSet {
            store.set(showsProjectIcons, for: AppSettings.projectRailShowsProjectIcons)
            onShowsProjectIconsChange?(showsProjectIcons)
        }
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

    /// Why `aiSessionCommand` cannot be used; shown under the field in the view's language.
    private(set) var aiSessionCommandError: AISessionCommandError?

    /// The agent the sparkle starts until one is picked from its menu (`terminal.aiDefaultAgent`, step 50 A2). A change
    /// also forgets the last-used agent, so the sparkle starts the new default at once.
    var defaultAgent: AIAgentChoice {
        didSet {
            guard defaultAgent != oldValue, !isReadingStore else { return }
            store.set(defaultAgent, for: AppSettings.aiDefaultAgent)
            store.set(nil, for: AppSettings.aiLastUsedAgent)
        }
    }

    /// Whether the Custom command field shows: only while Custom is the default agent, since only Custom runs that
    /// command (step 50 follow-up f1). The stored command is kept while the field is hidden.
    var showsCustomCommand: Bool {
        defaultAgent == .custom
    }

    /// Whether New AI Session names Claude Code sessions after the project folder (`terminal.aiNamesClaudeSessions`).
    var namesClaudeSessions: Bool {
        didSet { store.set(namesClaudeSessions, for: AppSettings.aiNamesClaudeSessions) }
    }

    /// Whether the AI sessions that ran at an update relaunch start again in their tabs
    /// (`terminal.resumesAgentsAfterUpdate`, AUTORESUME).
    var resumesAgentsAfterUpdate: Bool {
        didSet { store.set(resumesAgentsAfterUpdate, for: AppSettings.resumesAgentsAfterUpdate) }
    }

    /// The coordinator's hub folder as stored (`terminal.aiCoordinatorFolder`); empty: not chosen. Changed only by
    /// `+Coordinator` (Choose…, Clear) and `refresh()` (the first launch stores it).
    var coordinatorFolderPath: String

    @ObservationIgnored let store: any SettingsStore
    /// Choose…'s folder picker (`+Coordinator`).
    @ObservationIgnored let coordinatorFolderPicker: any FolderPicking
    @ObservationIgnored private var isReadingStore = false
    /// Called after Choose… or Clear stored a hub folder (Send to Coordinator…'s menus follow it, G9).
    @ObservationIgnored var onCoordinatorFolderChange: (@MainActor () -> Void)?
    /// Called after the Show project icons switch changed (the composition root hands it to `ProjectIconStore`).
    @ObservationIgnored var onShowsProjectIconsChange: (@MainActor (Bool) -> Void)?
    @ObservationIgnored private let installError: @MainActor () -> ShellIntegrationError?

    /// - Parameters:
    ///   - installError: this app run's shell integration install error (`ShellEnvironmentLoader`).
    ///   - coordinatorFolderPicker: the coordinator folder row's Choose… picker (`CoordinatorFolderChooser`, which
    ///     turns down a project folder).
    init(
        store: any SettingsStore,
        installError: @escaping @MainActor () -> ShellIntegrationError? = { nil },
        coordinatorFolderPicker: any FolderPicking = CoordinatorFolderChooser.panel { nil }
    ) {
        self.store = store
        self.coordinatorFolderPicker = coordinatorFolderPicker
        namesClaudeSessions = store.value(for: AppSettings.aiNamesClaudeSessions)
        resumesAgentsAfterUpdate = store.value(for: AppSettings.resumesAgentsAfterUpdate)
        coordinatorFolderPath = store.value(for: AppSettings.aiCoordinatorFolder)
        self.installError = installError
        shellIntegrationError = installError()
        let command = store.value(for: AppSettings.aiSessionCommand)
        aiSessionCommand = command
        aiSessionCommandError = Self.validationError(of: command)
        defaultAgent = AIAgentSelection(store: store).defaultAgent
        showHiddenFiles = store.value(for: AppSettings.showHiddenFiles)
        respectGitignore = store.value(for: AppSettings.respectGitignore)
        usesPreviewTab = store.value(for: AppSettings.editorUsesPreviewTab)
        projectOpenTarget = store.value(for: AppSettings.projectOpenTarget)
        showsProjectIcons = store.value(for: AppSettings.projectRailShowsProjectIcons)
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
        let integrationError = installError()
        if integrationError != shellIntegrationError {
            shellIntegrationError = integrationError
        }
        refreshAIAgents()
    }

    /// `refresh()`'s AI agents group: the command, the default agent and the coordinator folder.
    private func refreshAIAgents() {
        let command = store.value(for: AppSettings.aiSessionCommand)
        if command != aiSessionCommand {
            aiSessionCommand = command
        }
        let folder = store.value(for: AppSettings.aiCoordinatorFolder)
        if folder != coordinatorFolderPath {
            coordinatorFolderPath = folder
        }
        let agent = AIAgentSelection(store: store).defaultAgent
        if agent != defaultAgent {
            isReadingStore = true // Shows what is in effect; writes nothing and keeps the last-used agent.
            defaultAgent = agent
            isReadingStore = false
        }
    }

    private func applyAISessionCommand() {
        aiSessionCommandError = Self.validationError(of: aiSessionCommand)
        guard aiSessionCommandError == nil else {
            return // The stored value is untouched: the last valid command stays in effect.
        }
        store.set(aiSessionCommand, for: AppSettings.aiSessionCommand)
    }

    private static func validationError(of value: String) -> AISessionCommandError? {
        do {
            _ = try AISessionCommand(settingsValue: value)
            return nil
        } catch {
            return error
        }
    }
}
