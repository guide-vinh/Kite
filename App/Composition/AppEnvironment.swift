import AppKit
import CoreKit
import FileSystemKit
import Foundation
import GitKit
import os
import ProcessKit
import TerminalKit
import TerminalUI

/// The composition root: the one place where services and view models are built and wired together.
@MainActor
final class AppEnvironment {
    /// Identifier of the Welcome window scene (shown when no project window is open).
    static let welcomeWindowID = "welcome"
    /// Identifier of the project window scene: each window presents its `ProjectWindowID` (its projects are in
    /// `projectWindows`).
    static let projectWindowID = "project"

    let appName: String
    /// Recents, open errors and launch restore; shared by every window.
    let projectPicker: ProjectPickerViewModel
    /// The workspaces of the open project windows, built by the factory below.
    let workspaces: WorkspaceRegistry
    /// The settings store every service and view model receives. Read-only; exposed for tests.
    let settingsStore: any SettingsStore
    /// Read and save failures of `settingsStore`, shown in every window's error banner.
    let settingsErrors: SettingsErrorCenter
    /// Theme, appearance, terminal theme and font: one instance shared by every window and every terminal panel, so a
    /// change reaches all of them live.
    let appearanceSettings: AppearanceSettingsViewModel
    /// Settings > General: the file tree defaults for new windows.
    let generalSettings: GeneralSettingsViewModel
    /// Settings > Keymap: the keymap preset every menu, window and key handler reads (one instance for the app).
    let keymapSettings: KeymapSettingsViewModel
    /// Settings > Terminal: over `appearanceSettings`, plus the installed monospaced fonts.
    let terminalSettings: TerminalSettingsViewModel
    /// Settings > Terminal, Kite terminal section: Option as Meta, scrollback, scroll to bottom on input.
    let terminalEngineSettings: TerminalEngineSettingsViewModel
    /// Settings > Terminal, Behaviour section: Shift-Return new line, folder of new tabs, copy on select.
    let terminalBehaviorSettings: TerminalBehaviorSettingsViewModel
    /// Background notifications and the Dock badge of every terminal panel (step 50 W4; `+TerminalNotifications`).
    let terminalAttention: TerminalAttentionCenter
    /// Secure input at the focused terminal's password prompts (FR-TERM-88), one owner for the app.
    let terminalSecureInput: TerminalSecureInputCoordinator
    /// Settings → Shell, Notifications group.
    let terminalNotificationSettings: TerminalNotificationSettingsViewModel
    /// Creates every terminal session (Kite's own terminal). Exposed for tests.
    let terminalSessionProvider: KiteTerminalSessionProvider
    /// The login-shell environment, resolved once per app run (`start()`), shared by git and the terminal.
    let shellEnvironmentLoader: ShellEnvironmentLoader
    /// Logs the cold-launch time once, when the first window appears.
    let launchTimer: LaunchTimer
    /// Asks before quitting while a window has unsaved changes (handed to the app delegate).
    let terminationGuard: TerminationGuard
    /// Which Settings tab is shown and which control takes focus (Search Everywhere's Settings rows).
    let settingsNavigation: SettingsNavigationViewModel
    /// What every window's Search Everywhere shares: the main menu's actions, Settings navigation, recent actions.
    let searchEverywhere: SearchEverywhereContext
    /// Double-⇧ (an app-wide event monitor, ADR 0034); installed by `KiteApp` once a window appears, not here, so
    /// building an environment (e.g. in tests) installs nothing.
    let doubleShiftMonitor: DoubleShiftMonitor
    /// The project windows by project and by id, for the project rail (each project window registers itself).
    let projectWindowSwitcher: AppKitProjectWindowSwitcher
    /// Which window holds which projects, and the active one of each (persisted for the next launch).
    let projectWindows: ProjectWindowsModel
    /// Where every opened project goes (the current window, a new window, or the window that already holds it).
    let projectWindowRouter: ProjectWindowRouter
    /// The project rail of every project window: one instance, so one terminal poll serves all windows.
    let projectRail: ProjectRailViewModel
    /// The project quick switcher (⌃⌘P): one instance, its card shown in the window that asked. Builds nothing until
    /// it is presented.
    let projectSwitcher: ProjectSwitcherViewModel
    /// Check for Updates… and the automatic-check setting, over Sparkle when this build has a feed and a key.
    let updates: UpdatesViewModel
    /// Window → Coordinator and the rail's top tile (step 52, `+Coordinator`).
    let coordinator: CoordinatorLauncher
    /// The coordinator's first-launch introduction and the tile's state (HUBINTRO, `+Coordinator`).
    let coordinatorIntro: CoordinatorIntroViewModel
    /// The menu bar's AI sessions icon and panel, and its view model (step 51, `+MenuBarSessions`).
    let menuBar: MenuBarStatusItemController
    /// Re-checks the recent folders when the menu bar opens or Kite becomes active (AUDIT3 WL3).
    let recentsAvailability: RecentProjectsAvailabilityTrigger
    /// Finds a Claude Code tab's session files (CHATVIEW, `+MenuBarSessions`); the facts reader shares it.
    let claudeSessionLocator: any ClaudeSessionLocating
    /// Makes a tab's Chat view model when its Chat opens (CHATVIEW, `+Chat`).
    let chatViews: ChatViewModelFactory
    /// Where Chat shows and the Claude Code folder (Settings → General, every window's panes; `+Chat`).
    let chatSettings: ChatSettingsViewModel
    /// The sessions board's view model and "Next session that needs you" (G3, `+SessionsBoard`).
    let sessionsBoard: SessionsBoardViewModel
    /// File > Open File… and files from the Dock or `open -a` (FR-PRJ-11, `+Files`).
    let fileOpener: FileOpenRouter
    let droppedItems: DroppedItemsOpener
    /// New AI Session in New Worktree… and Remove Worktree… (G5, `+Worktrees`).
    let worktrees: WorktreeActions
    /// The trust step before user-started git actions in a repository with code of its own (GITTRUST).
    let repositoryTrust: RepositoryTrustViewModel
    /// Send to Coordinator… (G9, `+HubHandoff`).
    let hubHandoff: HubHandoffViewModel
    /// The Coordinator dashboard beside the hub window's terminal (HUBV2, `+HubDashboard`).
    let hubDashboard: HubDashboardViewModel
    /// The projects' own app icons in every avatar (`+ProjectIcons`).
    let projectIcons: ProjectIconStore
    /// The Terms & Conditions asked at launch and shown from the Kite menu (TERMS, `+Terms`).
    let terms: TermsViewModel
    #if DEBUG
        /// The live-check harness's command channel, only in its renamed copy's Debug build (LIVEFREE,
        /// `LiveCheckHook`).
        private(set) var liveCheckHook: LiveCheckHook?
        /// Keeps the copy's windows on the harness's screen (SECONDSCREEN, `LiveCheckWindowPlacer`); copy only.
        private(set) var liveCheckWindowPlacer: LiveCheckWindowPlacer?
    #endif

    /// Builds every part in the order of `+Assembly` and `+WindowAssembly`, then wires what needs the finished
    /// environment (`connectParts`).
    init(bundle: Bundle = .main, processEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        let context = Self.context(bundle: bundle, processEnvironment: processEnvironment)
        (appName, launchTimer) = (context.appName, context.launchTimer)
        (settingsErrors, settingsStore) = (context.settingsErrors, context.store)
        (terms, appearanceSettings, keymapSettings, updates, terminalSettings) = Self.settingsParts(context)
        let shell = Self.shellParts(context)
        (shellEnvironmentLoader, repositoryTrust, claudeSessionLocator) = (shell.loader, shell.trust, shell.locator)
        (chatViews, chatSettings, projectIcons) = (shell.chatViews, shell.chatSettings, shell.icons)
        let terminal = Self.terminalParts(context)
        (terminalEngineSettings, terminalSecureInput, terminalBehaviorSettings, terminalAttention) = (
            terminal.engine, terminal.secureInput, terminal.behavior, terminal.attention
        )
        (terminalNotificationSettings, terminalSessionProvider) = (terminal.notificationSettings, terminal.provider)
        (settingsNavigation, searchEverywhere) = Self.searchParts()
        (projectPicker, recentsAvailability) = Self.pickerParts(context, shell: shell)
        workspaces = Self.registry(
            context, shell: shell, terminal: terminal, appearance: appearanceSettings,
            searchEverywhere: searchEverywhere, updates: updates
        )
        terminationGuard = Self.terminationGuard(registry: workspaces, services: shell.services)
        doubleShiftMonitor = Self.doubleShiftMonitor(workspaces: workspaces)
        let window = Self.windowParts(context, picker: projectPicker, registry: workspaces, shell: shell, terms: terms)
        (projectWindowSwitcher, projectWindows, generalSettings, projectWindowRouter) = (
            window.switcher, window.windows, window.general, window.router
        )
        (coordinator, coordinatorIntro, hubHandoff) = Self.hubParts(
            context, window: window, picker: projectPicker, registry: workspaces, terms: terms
        )
        let windowCoordinator: ProjectWindowCoordinator
        (fileOpener, droppedItems, windowCoordinator, worktrees, projectRail, sessionsBoard) = Self.fileParts(
            context, window: window, picker: projectPicker, registry: workspaces, shell: shell,
            attention: terminalAttention
        )
        (hubDashboard, menuBar, projectSwitcher) = Self.dashboardParts(
            context, window: window, shell: shell, picker: projectPicker, registry: workspaces, rail: projectRail,
            board: sessionsBoard, hub: (coordinator, hubHandoff), appearance: appearanceSettings
        )
        connectParts(windowCoordinator: windowCoordinator, bundle: bundle, logger: context.logger)
    }

    /// The live-check hook and window placer (Debug, the harness's copy only), and what a closed project tells the
    /// window switcher, the quick switcher and the rail.
    private func connectParts(windowCoordinator: ProjectWindowCoordinator, bundle: Bundle, logger: Logger) {
        #if DEBUG
            liveCheckHook = Self.liveCheckHook(
                bundle: bundle, keymap: keymapSettings, registry: workspaces, dashboard: hubDashboard,
                rail: projectRail, board: sessionsBoard, updates: updates, logger: logger
            )
            liveCheckWindowPlacer = LiveCheckWindowPlacer.installIfRequested(
                bundle: bundle, arguments: ProcessInfo.processInfo.arguments, logger: logger
            )
        #endif
        windowCoordinator.didCloseProject = { [projectWindowSwitcher, projectSwitcher, projectRail] url in
            projectWindowSwitcher.unregister(url)
            projectSwitcher.projectClosed(url)
            projectRail.projectsDidChange()
        }
    }

    /// Resolves the login-shell environment once. Called from every window's `.task` (the loader is single-flight,
    /// so the login shell runs once per app run); constructing an `AppEnvironment` (e.g. in tests) never spawns it.
    func start() async {
        await shellEnvironmentLoader.load()
    }

    /// Kite's own terminal, its options read from `store` at each new tab; the view reads the input behaviour from
    /// `store` when it applies; sessions follow `live` (the Settings scrollback length and key options) while they run.
    /// ⌘-clicked project files go to `linkRouter` (it holds the registry weakly; the provider's closures hold the
    /// router). Every shell gets `program` (step 50 A10). Internal so tests build the provider the way the app does.
    static func terminalSessionProvider(
        store: any SettingsStore, loggers: LoggerFactory, linkRouter: TerminalEditorLinkRouter,
        live: (scrollback: TerminalScrollbackLength, keys: TerminalKeyOptions), program: TerminalProgramIdentity?,
        clipboardName: String? = nil
    ) -> KiteTerminalSessionProvider {
        KiteTerminalSessionProvider(
            loggerFactory: loggers, foregroundInspector: LibprocForegroundProcessInspector(),
            options: { KiteTerminalOptions(store: store) },
            inputBehavior: { @MainActor in TerminalInputBehavior(store: store) },
            openFileInEditor: { linkRouter.open($0) }, program: program,
            scrollback: live.scrollback, openImage: { linkRouter.openImage($0) }, pasteboardName: clipboardName,
            keyOptions: live.keys
        )
    }
}
