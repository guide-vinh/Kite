import AppKit
import CoreKit
import Foundation
import Observation
import os

/// The terminal panel of one workspace: its tabs, the selected tab and keyboard focus.
///
/// Waits for the app's login-shell environment (`ShellEnvironmentLoader`), then opens the first tabs once: the
/// project's remembered tabs (`+Restore`, FR-TERM-18) or one tab. Every session runs the login shell with that
/// environment, in the project root or the tab's folder. Sessions belong to their tab;
/// switching tabs never recreates a session or its view.
///
/// Observes the shared `AppearanceSettingsViewModel`: a change of the terminal theme (or of the app theme it matches)
/// or of the terminal font is applied to every open session of every window, without recreating any view.
@MainActor
@Observable
final class TerminalTabsViewModel {
    /// Tabs in display order.
    private(set) var tabs: [TerminalTab] = []
    private(set) var selectedTabID: UUID?
    /// The tab whose terminal view (or a descendant) is the window's first responder.
    private(set) var focusedTabID: UUID?
    /// The tab whose pill shows the rename field (`+Rename`); `nil` when none.
    var renamingTabID: UUID?
    private(set) var isFallbackNoticeDismissed = false
    /// The tabs whose foreground job is Claude Code / Codex as of the project rail's last probe round (`+Claude`).
    var claudeTabIDs: Set<UUID> = []
    var codexTabIDs: Set<UUID> = []
    /// What the sparkle and its agent menu show (`+AgentPicker`, step 50 A2).
    var agentPicker = AIAgentPickerState()
    /// New AI Session's notice (`+AISession`), shown until dismissed or the next attempt.
    var aiSessionNotice: AISessionNotice?
    /// The window's "terminate running processes?" question (tab close, window close, quit).
    let terminationPrompter = TerminalTerminationPrompter()
    /// The shared appearance settings (one instance for every window); the workspace's editors read the code font
    /// from it too.
    @ObservationIgnored let appearance: AppearanceSettingsViewModel

    @ObservationIgnored private let loader: ShellEnvironmentLoader
    @ObservationIgnored private let sessionProvider: any TerminalSessionProvider
    @ObservationIgnored private let configurationFactory: TerminalConfigurationFactory
    @ObservationIgnored let appearanceSync: TerminalAppearanceSync
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let aiSession: AISessionServices
    /// The tools New AI Session is looking for in the login shell, one entry per check still running (review B-m3).
    /// The tabs are already open meanwhile; the button stays enabled and its help names the tool (`+AISession`,
    /// UX1-10).
    var aiToolsBeingChecked: [String] = []
    @ObservationIgnored private var didOpenFirstTab = false
    /// Called after the user opened a tab (`newTab`), not for the first tab `activate()` opens.
    @ObservationIgnored var onUserOpenedTab: (@MainActor () -> Void)?
    /// Asked before the user opens a tab (`newTab`): the workspace closes its cards; `false` (no tab) while git runs.
    @ObservationIgnored var makeRoomForUserTab: @MainActor () -> Bool = { true }
    /// Given the retry of a `newTab` that `makeRoomForUserTab` refused: the workspace runs it when git ends (UX1-18).
    @ObservationIgnored var deferUserTab: @MainActor (@escaping @MainActor () -> Void) -> Void = { _ in }
    /// Whether a tab shown on its own (not asked by the user) may take the keyboard: not while a card is open.
    @ObservationIgnored var mayTakeFocusOnShow: @MainActor () -> Bool = { true }
    @ObservationIgnored private(set) var isClosed = false
    /// Whether the Terminal tool window is shown, and the project window is on screen (`+Bell`).
    @ObservationIgnored var isPanelShown = true
    @ObservationIgnored var isWindowOnScreen = true
    /// The tab that was in view at the last `updateViewedTab()` (`+Bell`).
    @ObservationIgnored var viewedTabID: UUID?
    /// The system's Reduce Motion and the time for the bell (`+Bell`); replaced in tests.
    @ObservationIgnored var bellReduceMotion: @MainActor () -> Bool = {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    @ObservationIgnored var bellClock: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// The agent state's clock, stale checks and notification centre (`+AgentState`); replaced in tests.
    @ObservationIgnored let agentHooks = TerminalAgentHooks()
    /// Where the tabs are remembered (`+Restore`); `nil` (tests, renders): nothing is read or written.
    @ObservationIgnored let memory: TerminalTabsMemory?
    @ObservationIgnored let projectRoot: URL
    /// Set once the first tabs opened (restored, or one fresh tab); only then are the tabs written (`+Restore`).
    @ObservationIgnored var hasSettledFirstTabs = false
    @ObservationIgnored var folderRefresh: Task<Void, Never>?
    /// Where ⌘T and "+" start their shell (`+NewTabFolder`); `nil` (tests, renders): always the project root.
    @ObservationIgnored let newTabPlacement: TerminalNewTabPlacement?
    /// The ⌘T tab waiting for the selected shell's folder (`+NewTabFolder`); tests await it.
    @ObservationIgnored var pendingNewTab: Task<Void, Never>?
    /// Records every session's commands into the project's command history (FR-TERM-20); set by the workspace.
    @ObservationIgnored var commandRecorder: CommandHistoryRecorder?

    init(
        loader: ShellEnvironmentLoader,
        sessionProvider: any TerminalSessionProvider,
        appearance: AppearanceSettingsViewModel,
        projectRoot: URL,
        logger: Logger,
        aiSession: AISessionServices,
        memory: TerminalTabsMemory? = nil,
        newTabPlacement: TerminalNewTabPlacement? = nil,
        shellIntegration: @escaping @MainActor () -> Result<ShellIntegrationSetup, ShellIntegrationError>? = { nil }
    ) {
        self.loader = loader
        self.memory = memory
        self.newTabPlacement = newTabPlacement
        self.projectRoot = projectRoot
        self.sessionProvider = sessionProvider
        self.appearance = appearance
        appearanceSync = TerminalAppearanceSync(appearance: appearance)
        configurationFactory = TerminalConfigurationFactory(
            appearance: appearance, projectRoot: projectRoot, shellIntegration: shellIntegration
        )
        self.logger = logger
        self.aiSession = aiSession
        appearanceSync.sessions = { [weak self] in
            self?.tabs.compactMap(\.session) ?? []
        }
        appearanceSync.startObserving()
    }

    /// The resolved environment, or `nil` while it is still loading.
    var environment: ShellEnvironment? {
        guard case let .ready(environment) = loader.state else {
            return nil
        }
        return environment
    }

    /// Shown when the environment is the app's own one because the login shell could not be captured.
    var showsFallbackNotice: Bool {
        guard case .fallback = environment?.source else {
            return false
        }
        return !isFallbackNoticeDismissed
    }

    /// Waits until the environment is ready, then opens the first tab (only on the first call that gets there).
    /// Called from the panel's `.task`; returns early when that task is cancelled.
    func activate() async {
        guard await waitForEnvironment() != nil, !didOpenFirstTab, !isClosed else {
            return
        }
        didOpenFirstTab = true
        await openFirstTabs()
    }

    /// Opens and selects a tab; `false` while the environment is loading or the workspace is closed.
    /// - Parameter startupCommand: the line typed at the new shell's first prompt, New AI Session's only.
    @discardableResult
    func openTab(workingDirectory: URL?, startupCommand: String? = nil) -> Bool {
        guard let environment, !isClosed else {
            return false
        }
        let tab = TerminalTab(workingDirectory: workingDirectory)
        tabs.append(tab)
        selectedTabID = tab.id
        updateViewedTab()
        launch(in: tab, environment: environment, startupCommand: startupCommand)
        tabsDidChange()
        return true
    }

    /// Appends `restored` (named, each in its folder) in order, selects the one at `selectedIndex` and starts a fresh
    /// shell in each, as `openTab` does (`+Restore`). Nothing while the environment is loading or after close.
    func openRestoredTabs(_ restored: [TerminalTab], selectedIndex: Int) {
        guard let environment, !isClosed, restored.indices.contains(selectedIndex) else {
            return
        }
        tabs += restored
        selectedTabID = restored[selectedIndex].id
        updateViewedTab()
        restored.forEach { launch(in: $0, environment: environment) }
    }

    func select(id: UUID) {
        guard tabs.contains(where: { $0.id == id }) else {
            return
        }
        let isSwitch = selectedTabID != id
        selectedTabID = id
        updateViewedTab()
        if isSwitch {
            tabsDidChange()
        }
    }

    /// Ends the tab's shell and removes it; a selected tab passes the selection to its neighbour.
    func closeTab(id: UUID) {
        guard let index = tabs.firstIndex(where: { $0.id == id }) else {
            return
        }
        tabs[index].session?.terminate()
        forgetSavedScrollback(of: tabs[index]) // FR-TERM-25: a closed tab's saved output goes with it.
        tabs.remove(at: index)
        agentHooks.attention?.tabClosed(id)
        if focusedTabID == id {
            focusedTabID = nil
        }
        if selectedTabID == id {
            selectedTabID = tabs.isEmpty ? nil : tabs[min(index, tabs.count - 1)].id
        }
        updateViewedTab()
        tabsDidChange()
    }

    /// Closes the selected tab without asking (⌘W goes through `requestCloseSelectedTab()`, which asks when busy).
    func closeSelectedTab() {
        guard let selectedTabID else {
            return
        }
        closeTab(id: selectedTabID)
    }

    /// Starts a new session with the same configuration in the same tab (same id and position). Always a plain
    /// shell: a startup command is one-shot, so restarting a New AI Session tab does not type it again.
    func restart(id: UUID) {
        guard let environment, !isClosed, let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        tab.session?.terminate()
        launch(in: tab, environment: environment)
    }

    func dismissFallbackNotice() {
        isFallbackNoticeDismissed = true
    }

    /// Reported by the tab's host view whenever the window's first responder changes.
    func updateFocus(tabID: UUID, isFocused: Bool) {
        if isFocused {
            focusedTabID = tabID
        } else if focusedTabID == tabID {
            focusedTabID = nil
        }
    }

    /// The workspace is going away: ends every shell and removes all tabs. No tab opens afterwards.
    func terminateAll() {
        persistTabs() // The last known folders: a close or quit with live shells read them just before.
        folderRefresh?.cancel()
        pendingNewTab?.cancel()
        isClosed = true
        appearanceSync.stop()
        for tab in tabs {
            tab.session?.terminate()
            agentHooks.attention?.tabClosed(tab.id)
        }
        tabs = []
        agentHooks.attention?.refreshBadge()
        selectedTabID = nil
        focusedTabID = nil
    }

    // MARK: Private

    private func launch(in tab: TerminalTab, environment: ShellEnvironment, startupCommand: String? = nil) {
        guard environment.shell != nil else {
            logger.error("No usable login shell; the terminal tab shows an error")
            tab.fail(with: .start(.noUsableShell))
            return
        }
        let session = sessionProvider.makeSession(configuration: configurationFactory.configuration(
            for: environment,
            theme: theme,
            workingDirectory: tab.workingDirectory,
            startupCommand: startupCommand,
            restoredScrollback: tab.takeRestoredScrollback()
        ))
        guard let view = session.view as? NSView else {
            logger.error("Terminal session view is not an NSView; not starting it")
            tab.fail(with: .unsupportedView)
            return
        }
        let sessionID = session.id
        session.onExit = { [weak tab] status in
            tab?.sessionDidExit(sessionID: sessionID, status: status)
        }
        wireBell(of: session, in: tab)
        commandRecorder?.observe(session)
        wireShellIntegrationStatus(of: session, in: tab) // After the recorder: chains its callback.
        wireAgentState(of: session, in: tab) // Chains the bell, input, command and exit callbacks.
        wireViewportMovability(of: session, in: tab) // After the agent state, which sets `onAgentSignal`.
        tab.attach(session: session, view: view, shellName: environment.shell?.lastPathComponent)
        do {
            try session.start()
        } catch {
            // Only the error's case, never its text: that can hold a folder or shell name (SEC-05).
            logger.error("Terminal session failed to start: \(error.logLabel, privacy: .public)")
            tab.fail(with: .start(error))
        }
    }

    /// Returns the environment once the loader is ready, or `nil` if the calling task was cancelled first.
    func waitForEnvironment() async -> ShellEnvironment? {
        while !Task.isCancelled {
            if let environment {
                return environment
            }
            await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
                withObservationTracking {
                    _ = loader.state
                } onChange: {
                    continuation.resume()
                }
            }
        }
        return nil
    }
}
