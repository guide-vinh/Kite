import CoreKit
import Foundation

/// The later parts of `AppEnvironment.init`, in the order the app builds them: the project windows and their router,
/// the coordinator, file opens and worktrees, the project rail and sessions board, the hub dashboard and the menu bar.
/// Split from `AppEnvironment.swift` (file and function length); no behaviour change.
extension AppEnvironment {
    /// The window switcher, the project windows, Settings > General and the router that holds opens until the terms.
    static func windowParts(
        _ context: AppEnvironmentContext, picker: ProjectPickerViewModel, registry: WorkspaceRegistry,
        shell: AppEnvironmentShell, terms: TermsViewModel
    ) -> AppEnvironmentWindows {
        let (store, loader) = (context.store, shell.loader)
        let switcher = AppKitProjectWindowSwitcher()
        let windows = Self.projectWindows(store: store, logger: context.logger, picker: picker, registry: registry)
        let hubChooser = Self.coordinatorFolderChooser(windows: windows)
        let general = GeneralSettingsViewModel(
            store: store, installError: { loader.shellIntegrationError }, coordinatorFolderPicker: hubChooser
        )
        Self.follow(general, with: shell.icons)
        let router = ProjectWindowRouter(windows: windows, settings: store) {
            switcher.bringForward(window: $0)
        }
        router.isMinimized = { switcher.isMinimized(window: $0) }
        Self.holdOpens(of: router, until: terms)
        return AppEnvironmentWindows(
            switcher: switcher, windows: windows, hubChooser: hubChooser, general: general, router: router
        )
    }

    /// Window → Coordinator, its introduction and Send to Coordinator….
    static func hubParts(
        _ context: AppEnvironmentContext, window: AppEnvironmentWindows, picker: ProjectPickerViewModel,
        registry: WorkspaceRegistry, terms: TermsViewModel
    ) -> (CoordinatorLauncher, CoordinatorIntroViewModel, HubHandoffViewModel) {
        let (store, logger) = (context.store, context.logger)
        let launcher = Self.coordinatorLauncher(
            store: store, picker: picker, registry: registry, router: window.router,
            logger: logger
        )
        let intro = Self.coordinatorIntro(.init(
            store: store, launcher: launcher, chooser: window.hubChooser, registry: registry, windows: window.windows,
            terms: terms, generalSettings: window.general
        ))
        let handoff = Self.hubHandoff(.init(
            store: store, registry: registry, windows: window.windows, switcher: window.switcher, launcher: launcher,
            generalSettings: window.general, logger: logger
        ))
        return (launcher, intro, handoff)
    }

    /// File > Open File… and dropped files, the routes of terminal notifications, the window coordinator, the
    /// worktree actions, and the project rail with the sessions board over it.
    static func fileParts(
        _ context: AppEnvironmentContext, window: AppEnvironmentWindows, picker: ProjectPickerViewModel,
        registry: WorkspaceRegistry, shell: AppEnvironmentShell, attention: TerminalAttentionCenter
    ) -> (
        FileOpenRouter, DroppedItemsOpener, ProjectWindowCoordinator, WorktreeActions, ProjectRailViewModel,
        SessionsBoardViewModel
    ) {
        let (windows, router, switcher) = (window.windows, window.router, window.switcher)
        let fileOpener = Self.fileOpenRouter(
            windows: windows, picker: picker, registry: registry, router: router, logger: context.logger
        )
        let droppedItems = Self.droppedItemsOpener(
            windows: windows, picker: picker, registry: registry, router: router, files: fileOpener
        )
        Self.routeTerminalNotifications(of: attention, windows: windows, registry: registry, switcher: switcher)
        let coordinator = ProjectWindowCoordinator(windows: windows, workspaces: registry, fronting: switcher)
        let worktrees = Self.worktreeActions(.init(
            loader: shell.loader, services: shell.services, picker: picker, registry: registry, windows: windows,
            router: router, windowCoordinator: coordinator, logger: context.logger
        ))
        let logger = context.logger
        let rail = ProjectRailViewModel(
            source: registry, switcher: coordinator, revealer: WorkspaceFileRevealer(),
            pasteboard: GeneralPasteboardWriter(name: Self.clipboardName(bundle: context.bundle)), opener: picker,
            settings: context.store, announcer: ProjectRailAccessibilityAnnouncer(), logger: logger
        )
        let board = Self.sessionsBoard(
            registry: registry, windows: window.windows, switcher: window.switcher, rail: rail,
            timer: FocusJumpTimer(logger: logger)
        )
        return (fileOpener, droppedItems, coordinator, worktrees, rail, board)
    }

    /// The Coordinator dashboard, the menu bar's AI sessions icon and panel, and the project quick switcher.
    static func dashboardParts(
        _ context: AppEnvironmentContext, window: AppEnvironmentWindows, shell: AppEnvironmentShell,
        picker: ProjectPickerViewModel, registry: WorkspaceRegistry, rail: ProjectRailViewModel,
        board: SessionsBoardViewModel, hub: (launcher: CoordinatorLauncher, handoff: HubHandoffViewModel),
        appearance: AppearanceSettingsViewModel
    ) -> (HubDashboardViewModel, MenuBarStatusItemController, ProjectSwitcherViewModel) {
        let (store, logger, windows, switcher) = (context.store, context.logger, window.windows, window.switcher)
        let dashboard = Self.hubDashboard(.init(
            store: store, registry: registry, windows: windows, switcher: switcher, picker: picker,
            router: window.router, board: board, handoff: hub.handoff, launcher: hub.launcher,
            generalSettings: window.general, watcher: shell.services.watcher, logger: logger
        ))
        let menuBar = Self.menuBarSessions(.init(
            store: store, registry: registry, windows: windows, switcher: switcher,
            projectRouter: window.router, rail: rail, appearance: appearance,
            factsReader: shell.facts, claudeLocator: shell.locator,
            usageReader: Self.accountUsageReader(
                bundle: context.bundle, isUnderTest: context.isUnderTest, facts: shell.facts
            ),
            boardIsVisible: { [weak board] in board?.isVisible ?? false }
        ), appName: context.appName, isUnderTest: context.isUnderTest, logger: logger)
        let projectSwitcher = ProjectSwitcherViewModel(
            source: ProjectSwitcherRailSource(rail: rail, opener: picker), rail: rail
        )
        return (dashboard, menuBar, projectSwitcher)
    }
}
