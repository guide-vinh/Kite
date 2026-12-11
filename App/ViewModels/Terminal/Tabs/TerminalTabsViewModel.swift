import AppKit
import CoreKit
import Foundation
import Observation
import os
import TerminalUI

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
    /// The panel's selected tab: always one of `panelTabs` (a tab in the editor area is never selected here).
    private(set) var selectedTabID: UUID?
    /// The tab whose terminal view (or a descendant) is the window's first responder.
    private(set) var focusedTabID: UUID?
    /// The terminal that last had the keyboard, in the panel or the editor area (`+Placement`'s `actingTabID`).
    private(set) var lastFocusedTabID: UUID?
    /// The tab that became the coordinator's because Claude Code already ran in it (HUBICON, `+CoordinatorSearch`): a
    /// mark of its own, since that session was not started under the coordinator's name.
    var adoptedCoordinatorTabID: UUID?
    /// The tabs shown or focused so far, the latest first (`+CoordinatorSearch`).
    @ObservationIgnored var recentTabIDs: [UUID] = []
    /// The editor area's active tab when it is a terminal (`+Placement`'s `editorAreaActivated`); `nil` otherwise.
    var editorAreaActiveTabID: UUID?
    /// The terminal the unfocused editor pane shows (SPLIT, `+Placement`); `nil` unsplit or for a file there.
    var editorAreaOtherPaneTabID: UUID?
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
    /// The coordinator's "Try: …" hint over the hub's terminal (`+CoordinatorHint`, HUBINTRO).
    var showsCoordinatorHint = false
    /// In the panel or as editor tabs (`+LayoutMode`); read from the memory at init.
    var layoutMode: TerminalLayoutMode = .split
    /// The window's "terminate running processes?" question (tab close, window close, quit).
    let terminationPrompter = TerminalTerminationPrompter()
    /// The window's "N terminals are still running commands" question before an update relaunch (UPDATEWAIT).
    let updateWaitPrompter = UpdateWaitPrompter()
    /// The shared appearance settings (one instance for every window); the workspace's editors read the code font
    /// from it too.
    @ObservationIgnored let appearance: AppearanceSettingsViewModel

    @ObservationIgnored let sessionProvider: any TerminalSessionProvider
    /// Kite as the host of every tab's `TerminalSurface` (`+Surface`).
    @ObservationIgnored let host: KiteTerminalHost
    /// The logger subsystem of the surfaces' configuration.
    @ObservationIgnored let loggerSubsystem: String
    @ObservationIgnored let appearanceSync: TerminalAppearanceSync
    @ObservationIgnored let logger: Logger
    @ObservationIgnored let aiSession: AISessionServices
    /// The tools New AI Session is looking for in the login shell, one entry per check still running (review B-m3).
    /// The tabs are already open meanwhile; the button stays enabled and its help names the tool (`+AISession`,
    /// UX1-10).
    var aiToolsBeingChecked: [String] = []
    @ObservationIgnored private var didOpenFirstTab = false
    /// Called after a tab was removed (`closeTab`, `terminateAll`): its Chat closes with it (CHATVIEW privacy ADR).
    @ObservationIgnored var onTabClosed: (@MainActor (UUID) -> Void)?
    /// A tab the user closed (and its id), for Reopen Closed Tab (`+Reopen`).
    @ObservationIgnored var onClosedForReopen: (@MainActor (ClosedTerminalTab, UUID) -> Void)?
    /// Tabs that joined the editor area (opened or restored there, `+Placement`): the workspace adds them to the editor
    /// strip, as `entry` says (`EditorAreaTerminalEntry`).
    @ObservationIgnored var onEditorAreaTabsAdded: (@MainActor ([TerminalTab], EditorAreaTerminalEntry) -> Void)?
    /// A pill's Show Terminals as Tabs: the workspace switches the layout (`+TerminalLayout`).
    @ObservationIgnored var onMoveRequest: (@MainActor (UUID) -> Void)?
    /// `select(id:)` of an editor-area tab (a notification, the Run tool window): the workspace activates it.
    @ObservationIgnored var onRevealEditorAreaTab: (@MainActor (UUID) -> Void)?
    /// An editor-area terminal's place in the editor strip, written for the restore (DRAGTABS; set by the workspace).
    @ObservationIgnored var editorStripIndex: @MainActor (UUID) -> Int? = { _ in nil }
    /// The editor pane an editor-area terminal is in, written for the restore (SPLIT; set by the workspace).
    @ObservationIgnored var editorStripPane: @MainActor (UUID) -> EditorPane = { _ in .primary }
    /// The tab that takes the keyboard after a move (`+Placement`); until a terminal gains focus no other tab takes
    /// it on its own, whichever container updates last.
    @ObservationIgnored var focusClaimTabID: UUID?
    /// Called after the user opened a tab (`newTab`), not for the first tab `activate()` opens.
    @ObservationIgnored var onUserOpenedTab: (@MainActor () -> Void)?
    /// Asked before the user opens a tab (`newTab`): the workspace closes its cards; `false` (no tab) while git runs.
    @ObservationIgnored var makeRoomForUserTab: @MainActor () -> Bool = { true }
    /// Given the retry of a `newTab` that `makeRoomForUserTab` refused: the workspace runs it when git ends (UX1-18).
    @ObservationIgnored var deferUserTab: @MainActor (@escaping @MainActor () -> Void) -> Void = { _ in }
    /// Whether a tab shown on its own (not asked by the user) may take the keyboard: not while a card is open.
    @ObservationIgnored var mayTakeFocusOnShow: @MainActor () -> Bool = { true }
    @ObservationIgnored private(set) var isClosed = false
    /// Whether the Terminal tool window is shown, the editor area is (not under Maximize Terminal), and the project
    /// window is on screen (`+Bell`).
    @ObservationIgnored var isPanelShown = true
    @ObservationIgnored var isEditorAreaShown = true
    @ObservationIgnored var isWindowOnScreen = true
    /// The tabs that were in view at the last `updateViewedTab()` (`+Bell`): the panel's selected one and the editor
    /// area's active terminal.
    @ObservationIgnored var viewedTabIDs: Set<UUID> = []
    /// The system's Reduce Motion and the time for the bell (`+Bell`); replaced in tests.
    @ObservationIgnored var bellReduceMotion: @MainActor () -> Bool = {
        NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
    }

    @ObservationIgnored var bellClock: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// The agent state's clock, stale checks and notification centre (`+AgentState`); replaced in tests.
    @ObservationIgnored let agentHooks = TerminalAgentHooks()
    /// The session baselines' snapshot service and hold limit (`+SessionBaseline`); set by the workspace.
    @ObservationIgnored let baselineHooks = AISessionBaselineHooks()
    /// Where the tabs are remembered (`+Restore`); `nil` (tests, renders): nothing is read or written.
    @ObservationIgnored let memory: TerminalTabsMemory?
    @ObservationIgnored let projectRoot: URL
    /// Set once the first tabs opened (restored, or one fresh tab); only then are the tabs written (`+Restore`).
    @ObservationIgnored var hasSettledFirstTabs = false
    /// Called once the first tabs settled with none restored into the editor area (`+Restore`); set by the workspace.
    @ObservationIgnored var onFirstTabsSettledOutsideEditorArea: (@MainActor () -> Void)?
    @ObservationIgnored var folderRefresh: Task<Void, Never>?
    /// Where ⌘T and "+" start their shell (`+NewTabFolder`); `nil` (tests, renders): always the project root.
    @ObservationIgnored let newTabPlacement: TerminalNewTabPlacement?
    /// The ⌘T tab waiting for the selected shell's folder (`+NewTabFolder`); tests await it.
    @ObservationIgnored var pendingNewTab: Task<Void, Never>?
    /// Records every session's commands into the project's command history (FR-TERM-20); set by the workspace.
    @ObservationIgnored var commandRecorder: CommandHistoryRecorder?
    /// The focused tab's password prompt checks and secure input request (`+SecureInput`, FR-TERM-88).
    @ObservationIgnored let secretPromptWatch = TerminalSecretPromptWatch()

    init(
        loader: ShellEnvironmentLoader,
        sessionProvider: any TerminalSessionProvider,
        appearance: AppearanceSettingsViewModel,
        projectRoot: URL,
        logger: Logger,
        aiSession: AISessionServices,
        memory: TerminalTabsMemory? = nil,
        newTabPlacement: TerminalNewTabPlacement? = nil,
        shellIntegration: @escaping @MainActor () -> Result<ShellIntegrationSetup, ShellIntegrationError>? = { nil },
        loggerSubsystem: String = ProcessInfo.processInfo.processName
    ) {
        self.memory = memory
        layoutMode = Self.storedLayoutMode(for: projectRoot, memory: memory)
        self.newTabPlacement = newTabPlacement
        self.projectRoot = projectRoot
        self.sessionProvider = sessionProvider
        self.appearance = appearance
        let appearanceSync = TerminalAppearanceSync(appearance: appearance)
        self.appearanceSync = appearanceSync
        host = KiteTerminalHost(
            loader: loader, appearanceSettings: appearance, appearanceSync: appearanceSync,
            configurationFactory: TerminalConfigurationFactory(
                appearance: appearance, projectRoot: projectRoot, shellIntegration: shellIntegration
            ),
            settings: aiSession.settings
        )
        self.loggerSubsystem = loggerSubsystem
        self.logger = logger
        self.aiSession = aiSession
        appearanceSync.sessions = { [weak self] in
            self?.tabs.compactMap(\.session) ?? []
        }
        appearanceSync.startObserving()
    }

    /// The resolved environment, or `nil` while it is still loading.
    var environment: ShellEnvironment? {
        host.readyEnvironment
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

    /// Opens a tab and returns it; `nil` while the environment is loading or the workspace is closed. A panel tab is
    /// selected; an editor-area tab is not (the strip shows it), so callers act on the returned tab, never on
    /// `selectedTab` (crossmode F1/F2: in Tabs layout `selectedTab` is another tab or none).
    /// - Parameter startupCommand: the line typed at the new shell's first prompt, New AI Session's only.
    /// - Parameter inEditorArea: the tab opens in the editor area's strip (`+Placement`), not in the panel; always
    ///   while the terminals are shown as tabs (`+LayoutMode`).
    @discardableResult
    func openTab(workingDirectory: URL?, startupCommand: String? = nil, inEditorArea: Bool = false) -> TerminalTab? {
        guard let environment, !isClosed else {
            return nil
        }
        let inEditorArea = inEditorArea || showsTerminalsAsTabs
        let tab = makeTab(workingDirectory: workingDirectory)
        tab.isInEditorArea = inEditorArea
        tabs.append(tab)
        if !inEditorArea {
            selectedTabID = tab.id
        }
        updateViewedTab()
        launch(in: tab, environment: environment, startupCommand: startupCommand)
        tabsDidChange()
        if inEditorArea {
            onEditorAreaTabsAdded?([tab], .opened)
        }
        return tab
    }

    /// Sets the panel's selection (`+Placement`, `+Restore`): `nil` or one of `panelTabs`.
    func setPanelSelection(_ id: UUID?) {
        selectedTabID = id
        updateViewedTab()
    }

    /// Sets the tab order (`+Restore` appends, `+Placement` moves a tab to the panel's end).
    func setTabOrder(_ order: [TerminalTab]) {
        tabs = order
    }

    func select(id: UUID) {
        guard let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        focusClaimTabID = nil
        guard !tab.isInEditorArea else {
            onRevealEditorAreaTab?(id)
            return
        }
        let isSwitch = selectedTabID != id
        selectedTabID = id
        noteTabUsed(id)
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
        noteClosedForReopen(tabs[index], at: index)
        tabs[index].surface.terminate()
        forgetSavedScrollback(of: tabs[index]) // FR-TERM-25: a closed tab's saved output goes with it.
        let panelIndex = panelTabs.firstIndex { $0.id == id }
        tabs.remove(at: index)
        agentHooks.attention?.tabClosed(id)
        onTabClosed?(id)
        if focusedTabID == id {
            focusedTabID = nil
        }
        if selectedTabID == id {
            selectedTabID = panelTabs.isEmpty ? nil : panelTabs[min(panelIndex ?? 0, panelTabs.count - 1)].id
        }
        if editorAreaActiveTabID == id {
            editorAreaActiveTabID = nil
        }
        updateViewedTab()
        tabsDidChange()
        checkSecretPromptNow()
    }

    /// Starts a new session with the same configuration in the same tab (same id and position). Always a plain
    /// shell: a startup command is one-shot, so restarting a New AI Session tab does not type it again.
    func restart(id: UUID) {
        guard let environment, !isClosed, let tab = tabs.first(where: { $0.id == id }) else {
            return
        }
        tab.surface.terminate()
        launch(in: tab, environment: environment)
        checkSecretPromptNow()
    }

    func dismissFallbackNotice() {
        isFallbackNoticeDismissed = true
    }

    /// Reported by the tab's host view whenever the window's first responder changes.
    func updateFocus(tabID: UUID, isFocused: Bool) {
        let previous = focusedTabID
        if isFocused {
            focusedTabID = tabID
            lastFocusedTabID = tabID
            noteTabUsed(tabID)
            focusClaimTabID = nil
        } else if focusedTabID == tabID {
            focusedTabID = nil
        }
        if focusedTabID != previous {
            checkSecretPromptNow()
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
            tab.surface.terminate()
            agentHooks.attention?.tabClosed(tab.id)
            onTabClosed?(tab.id)
        }
        tabs = []
        agentHooks.attention?.refreshBadge()
        selectedTabID = nil
        focusedTabID = nil
        checkSecretPromptNow()
    }
}
