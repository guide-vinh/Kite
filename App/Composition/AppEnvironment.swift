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
    /// The live-check harness's command channel, only in its renamed copy's Debug build (LIVEFREE, `LiveCheckHook`).
    private(set) var liveCheckHook: LiveCheckHook?
    /// Keeps the copy's windows on the harness's screen (SECONDSCREEN, `LiveCheckWindowPlacer`); copy only.
    private(set) var liveCheckWindowPlacer: LiveCheckWindowPlacer?
    #endif

    init(bundle: Bundle = .main, processEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        #if DEBUG
        // The live-check copy relaunched by Sparkle keeps the harness's fixture shell (`LiveCheckShellPolicy`).
        let processEnvironment = LiveCheckShellPolicy.environment(
            processEnvironment, bundleID: bundle.bundleIdentifier ?? ""
        )
        #endif
        let appName = Self.appName(from: bundle)
        let subsystem = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let loggerFactory = LoggerFactory(subsystem: subsystem)
        let logger = loggerFactory.logger(for: .app)
        launchTimer = LaunchTimer(logger: logger)
        let isUnderTest = processEnvironment[LaunchEnvironment.underTestKey] == LaunchEnvironment.enabledValue
        let settingsErrors = SettingsErrorCenter()
        self.settingsErrors = settingsErrors
        let store = Self.settingsStore(isUnderTest: isUnderTest, logger: logger, errors: settingsErrors)
        settingsStore = store
        let terms = Self.terms(store: store, isUnderTest: isUnderTest)
        self.terms = terms
        let appearance = AppearanceSettingsViewModel(
            store: store, appearanceApplier: Self.appearanceApplier(isUnderTest: isUnderTest)
        )
        appearanceSettings = appearance
        keymapSettings = KeymapSettingsViewModel(store: store)
        updates = Self.updates(bundle: bundle, isUnderTest: isUnderTest, store: store, logger: logger)
        terminalSettings = TerminalSettingsViewModel(
            appearance: appearance, fontLister: FontManagerMonospacedFontLister()
        )
        let runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        let loader = Self.shellEnvironmentLoader(
            runner: runner, processEnvironment: processEnvironment, loggerFactory: loggerFactory,
            shellIntegration: Self.shellIntegrationPreparer(
                bundle: bundle, isUnderTest: isUnderTest, logger: logger
            )
        )
        shellEnvironmentLoader = loader
        let trust = RepositoryTrustViewModel(store: store)
        repositoryTrust = trust
        var services = Self.workspaceServices(
            isUnderTest: isUnderTest,
            runner: runner, store: store, trust: trust, loggerFactory: loggerFactory, logger: logger
        )
        services.commandHistory = Self.commandHistoryStore(
            bundle: bundle, isUnderTest: isUnderTest, loggerFactory: loggerFactory, logger: logger
        )
        let agentSessions = Self.agentSessionReaders(
            isUnderTest: isUnderTest, loader: loader, store: store, logger: loggerFactory.logger(for: .processKit)
        )
        claudeSessionLocator = agentSessions.locator
        (chatViews, chatSettings, services.chat) = Self.chat(
            locator: agentSessions.locator, facts: agentSessions.facts, store: store, loggerFactory: loggerFactory
        )
        let icons = Self.projectIconStore(store: store)
        projectIcons = icons
        services.projectIcons = icons
        let scrollback = TerminalScrollbackLength(lines: store.value(for: AppSettings.terminalScrollbackLines))
        let keyOptions = TerminalKeyOptions(store: store)
        terminalEngineSettings = TerminalEngineSettingsViewModel(
            store: store, scrollback: scrollback, keyOptions: keyOptions
        )
        let secureInput = Self.terminalSecureInput(isUnderTest: isUnderTest, logger: logger)
        terminalSecureInput = secureInput
        terminalBehaviorSettings = TerminalBehaviorSettingsViewModel(store: store)
        terminalBehaviorSettings.onSecureInputChange = { secureInput.update() }
        let notifications = Self.terminalNotifications(isUnderTest: isUnderTest, store: store, logger: logger)
        terminalAttention = notifications.center
        terminalNotificationSettings = notifications.settings
        let linkRouter = TerminalEditorLinkRouter(logger: logger)
        let sessionProvider = Self.terminalSessionProvider(
            store: store, loggers: loggerFactory, linkRouter: linkRouter,
            live: (scrollback, keyOptions), program: TerminalProgramIdentity(bundle: bundle),
            clipboardName: Self.clipboardName(bundle: bundle)
        )
        terminalSessionProvider = sessionProvider
        self.appName = appName
        let navigation = SettingsNavigationViewModel()
        settingsNavigation = navigation
        let searchContext = Self.searchEverywhereContext(settingsNavigation: navigation)
        searchEverywhere = searchContext
        let branches = Self.recentBranches(loader: loader, services: services, logger: logger)
        let picker = Self.projectPicker(
            store: store, appName: appName, recentBranches: branches, restoresOpenProjects: !isUnderTest,
            logger: logger, settingsErrors: settingsErrors
        )
        projectPicker = picker
        recentsAvailability = RecentProjectsAvailabilityTrigger(mainMenu: { NSApp.mainMenu }) { [weak picker] in
            await picker?.refreshAvailability()
        }
        let openProjects = OpenProjectsLookup()
        let registry = Self.workspaceRegistry(
            store: store, loader: loader, services: services, sessionProvider: sessionProvider,
            appearance: appearance, searchEverywhere: searchContext, logger: logger, loggerSubsystem: subsystem,
            settingsErrors: settingsErrors, attention: notifications.center, secureInput: secureInput,
            scrollback: Self.terminalScrollbackStore(
                bundle: bundle,
                isUnderTest: isUnderTest,
                logger: logger
            ), openProjects: openProjects, updateResumes: Self.updateRelaunchResumes(store: store, bundle: bundle),
            claudeLaunch: Self.claudeLaunchSettings(
                bundle: bundle, isUnderTest: isUnderTest, runner: runner, store: store,
                logger: loggerFactory.logger(for: .processKit)
            )
        )
        openProjects.registry = registry
        Self.recordUpdateResumes(on: updates, registry: registry, store: store, bundle: bundle)
        Self.holdUpdateRelaunch(on: updates, registry: registry, appName: appName, logger: logger)
        workspaces = registry
        linkRouter.lookup = registry
        terminationGuard = TerminationGuard(
            workspaces: { registry.openWorkspaces }, beforeQuit: Self.flushBeforeQuit(services.commandHistory)
        )
        doubleShiftMonitor = Self.doubleShiftMonitor(workspaces: registry)
        let switcher = AppKitProjectWindowSwitcher()
        projectWindowSwitcher = switcher
        let windows = Self.projectWindows(store: store, logger: logger, picker: picker, registry: registry)
        projectWindows = windows
        let hubChooser = Self.coordinatorFolderChooser(windows: windows)
        generalSettings = GeneralSettingsViewModel(
            store: store, installError: { loader.shellIntegrationError }, coordinatorFolderPicker: hubChooser
        )
        Self.follow(generalSettings, with: icons)
        projectWindowRouter = ProjectWindowRouter(windows: windows, settings: store) {
            switcher.bringForward(window: $0)
        }
        projectWindowRouter.isMinimized = { switcher.isMinimized(window: $0) }
        Self.holdOpens(of: projectWindowRouter, until: terms)
        coordinator = Self.coordinatorLauncher(
            store: store, picker: picker, registry: registry, router: projectWindowRouter,
            logger: logger
        )
        coordinatorIntro = Self.coordinatorIntro(.init(
            store: store, launcher: coordinator, chooser: hubChooser, registry: registry, windows: windows,
            terms: terms, generalSettings: generalSettings
        ))
        hubHandoff = Self.hubHandoff(.init(
            store: store, registry: registry, windows: windows, switcher: switcher, launcher: coordinator,
            generalSettings: generalSettings, logger: logger
        ))
        fileOpener = Self.fileOpenRouter(
            windows: windows, picker: picker, registry: registry, router: projectWindowRouter, logger: logger
        )
        droppedItems = Self.droppedItemsOpener(
            windows: windows, picker: picker, registry: registry, router: projectWindowRouter, files: fileOpener
        )
        Self.routeTerminalNotifications(
            of: notifications.center,
            windows: windows,
            registry: registry,
            switcher: switcher
        )
        let coordinator = ProjectWindowCoordinator(windows: windows, workspaces: registry, fronting: switcher)
        worktrees = Self.worktreeActions(.init(
            loader: loader, services: services, picker: picker, registry: registry, windows: windows,
            router: projectWindowRouter, windowCoordinator: coordinator, logger: logger
        ))
        let rail = ProjectRailViewModel(
            source: registry, switcher: coordinator, revealer: WorkspaceFileRevealer(),
            pasteboard: GeneralPasteboardWriter(name: Self.clipboardName(bundle: bundle)), opener: picker,
            settings: store, announcer: ProjectRailAccessibilityAnnouncer(), logger: logger
        )
        projectRail = rail
        let board = Self.sessionsBoard(
            registry: registry, windows: windows, switcher: switcher, rail: rail, timer: FocusJumpTimer(logger: logger)
        )
        sessionsBoard = board
        hubDashboard = Self.hubDashboard(.init(
            store: store, registry: registry, windows: windows, switcher: switcher, picker: picker,
            router: projectWindowRouter, board: board, handoff: hubHandoff, launcher: self.coordinator,
            generalSettings: generalSettings, watcher: services.watcher, logger: logger
        ))
        menuBar = Self.menuBarSessions(.init(
            store: store, registry: registry, windows: windows, switcher: switcher,
            projectRouter: projectWindowRouter, rail: rail, appearance: appearance,
            factsReader: agentSessions.facts,
            usageReader: Self.accountUsageReader(
                bundle: bundle, isUnderTest: isUnderTest, facts: agentSessions.facts
            ),
            boardIsVisible: { [weak board] in board?.isVisible ?? false }
        ), appName: appName, isUnderTest: isUnderTest, logger: logger)
        let projectSwitcher = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: rail, opener: picker), rail: rail
        )
        self.projectSwitcher = projectSwitcher
        #if DEBUG
        liveCheckHook = Self.liveCheckHook(
            bundle: bundle, keymap: keymapSettings, registry: registry, dashboard: hubDashboard, rail: rail,
            board: board, updates: updates, logger: logger
        )
        liveCheckWindowPlacer = LiveCheckWindowPlacer.installIfRequested(
            bundle: bundle, arguments: ProcessInfo.processInfo.arguments, logger: logger
        )
        #endif
        coordinator.didCloseProject = { url in
            switcher.unregister(url)
            projectSwitcher.projectClosed(url)
            rail.projectsDidChange()
        }
    }

    /// Resolves the login-shell environment once. Called from every window's `.task` (the loader is single-flight,
    /// so the login shell runs once per app run); constructing an `AppEnvironment` (e.g. in tests) never spawns it.
    func start() async {
        await shellEnvironmentLoader.load()
    }

    /// Kite's own terminal, its options read from `store` at each new tab; the view reads the input behaviour from
    /// `store` when it applies; sessions follow `live` (the Settings scrollback length and key options) while they run. ⌘-clicked
    /// project files go to `linkRouter` (it holds the registry weakly; the provider's closures hold the router). Every
    /// shell gets `program` (step 50 A10). Internal so tests build the provider the way the app does.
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

    /// In-memory settings under tests (nothing is persisted), the user's defaults otherwise.
    /// Both report their failures to `errors`.
    private static func settingsStore(
        isUnderTest: Bool, logger: Logger, errors: SettingsErrorCenter
    ) -> any SettingsStore {
        if isUnderTest {
            logger.info("Running under tests with in-memory settings; nothing is persisted")
            return InMemorySettingsStore(logger: logger) { errors.deliver($0) }
        }
        // Composition root: the only place in the app that touches the process-wide defaults database.
        // Everything else receives it through the injected `SettingsStore`.
        return UserDefaultsSettingsStore(defaults: UserDefaults.standard, logger: logger) { errors.deliver($0) }
    }

    /// Sets `NSApp.appearance`, except under tests: the hosted test app keeps the host's appearance (tests set the
    /// appearance of their own windows).
    private static func appearanceApplier(isUnderTest: Bool) -> any AppAppearanceApplying {
        isUnderTest ? InertAppearanceApplier() : AppKitAppearanceApplier()
    }

    /// The real login-shell environment loader. Only the shell path and failure reasons are logged, never values.
    private static func shellEnvironmentLoader(
        runner: FoundationProcessRunner,
        processEnvironment: [String: String],
        loggerFactory: LoggerFactory,
        shellIntegration: ShellIntegrationPreparer?
    ) -> ShellEnvironmentLoader {
        ShellEnvironmentLoader(provider: LoginShellEnvironmentProvider(
            runner: runner,
            shellResolver: LoginShellResolver(
                environment: processEnvironment,
                accountShellPath: LoginShellResolver.accountShellPath
            ),
            inheritedEnvironment: processEnvironment,
            systemValues: .live(),
            logger: loggerFactory.logger(for: .processKit)
        ), shellIntegrationPreparer: shellIntegration)
    }
}
