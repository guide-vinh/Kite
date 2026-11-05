import AppKit
import CoreKit
import FileSystemKit
import Foundation
import GitKit
import os
import ProcessKit
import TerminalKit

/// The composition root: the one place where services and view models are built and wired together.
@MainActor
final class AppEnvironment {
    /// Identifier of the Welcome window scene (shown when no project window is open).
    static let welcomeWindowID = "welcome"
    /// Identifier of the project window scene: one window per project, presenting its canonical folder URL.
    static let projectWindowID = "project"

    let appName: String
    /// Recents, open errors and launch restore; shared by every window.
    let projectPicker: ProjectPickerViewModel
    /// The workspaces of the open project windows, built by the factory below.
    let workspaces: WorkspaceRegistry
    /// The settings store every service and view model receives. Read-only; exposed for tests.
    let settingsStore: any SettingsStore
    /// Theme, appearance, terminal theme and font: one instance shared by every window and every terminal panel, so a
    /// change reaches all of them live.
    let appearanceSettings: AppearanceSettingsViewModel
    /// Settings > General: the file tree defaults for new windows.
    let generalSettings: GeneralSettingsViewModel
    /// Settings > Keymap: the keymap preset every menu, window and key handler reads (one instance for the app).
    let keymapSettings: KeymapSettingsViewModel
    /// Settings > Terminal: over `appearanceSettings`, plus the installed monospaced fonts.
    let terminalSettings: TerminalSettingsViewModel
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
    /// Double-⇧ (the app's one event monitor, ADR 0034); installed by `KiteApp` once a window appears, not here, so
    /// building an environment (e.g. in tests) installs nothing.
    let doubleShiftMonitor: DoubleShiftMonitor
    /// The project windows by project, for the project rail (each project window registers itself).
    let projectWindowSwitcher: AppKitProjectWindowSwitcher
    /// The project rail of every project window: one instance, so one terminal poll serves all windows.
    let projectRail: ProjectRailViewModel

    init(bundle: Bundle = .main, processEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        let appName = Self.appName(from: bundle)
        let subsystem = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let loggerFactory = LoggerFactory(subsystem: subsystem)
        let logger = loggerFactory.logger(for: .app)
        launchTimer = LaunchTimer(logger: logger)
        let isUnderTest = processEnvironment[LaunchEnvironment.underTestKey] == LaunchEnvironment.enabledValue
        let store = Self.settingsStore(isUnderTest: isUnderTest, logger: logger)
        settingsStore = store
        let appearance = AppearanceSettingsViewModel(
            store: store, appearanceApplier: Self.appearanceApplier(isUnderTest: isUnderTest)
        )
        appearanceSettings = appearance
        generalSettings = GeneralSettingsViewModel(store: store)
        keymapSettings = KeymapSettingsViewModel(store: store)
        terminalSettings = TerminalSettingsViewModel(
            appearance: appearance, fontLister: FontManagerMonospacedFontLister()
        )
        let runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        let loader = Self.shellEnvironmentLoader(
            runner: runner, processEnvironment: processEnvironment, loggerFactory: loggerFactory
        )
        shellEnvironmentLoader = loader
        let services = Self.workspaceServices(
            runner: runner, store: store, loggerFactory: loggerFactory, logger: logger
        )
        let sessionProvider = SwiftTermSessionProvider(
            loggerFactory: loggerFactory, foregroundInspector: LibprocForegroundProcessInspector()
        )
        self.appName = appName
        let navigation = SettingsNavigationViewModel()
        settingsNavigation = navigation
        let searchContext = Self.searchEverywhereContext(settingsNavigation: navigation)
        searchEverywhere = searchContext
        let picker = Self.projectPicker(
            store: store, appName: appName, services: services, restoresOpenProjects: !isUnderTest, logger: logger
        )
        projectPicker = picker
        let registry = Self.workspaceRegistry(
            store: store, loader: loader, services: services, sessionProvider: sessionProvider,
            appearance: appearance, searchEverywhere: searchContext, logger: logger
        )
        workspaces = registry
        terminationGuard = TerminationGuard { registry.openWorkspaces }
        doubleShiftMonitor = Self.doubleShiftMonitor(workspaces: registry)
        let switcher = AppKitProjectWindowSwitcher()
        projectWindowSwitcher = switcher
        projectRail = ProjectRailViewModel(
            source: registry, switcher: switcher, revealer: WorkspaceFileRevealer(),
            pasteboard: GeneralPasteboardWriter(), opener: picker, logger: logger
        )
    }

    /// Resolves the login-shell environment once. Called from every window's `.task` (the loader is single-flight,
    /// so the login shell runs once per app run); constructing an `AppEnvironment` (e.g. in tests) never spawns it.
    func start() async {
        await shellEnvironmentLoader.load()
    }

    private static func projectPicker(
        store: any SettingsStore,
        appName: String,
        services: WorkspaceServices,
        restoresOpenProjects: Bool,
        logger: Logger
    ) -> ProjectPickerViewModel {
        ProjectPickerViewModel(
            store: store,
            picker: OpenPanelFolderPicker(),
            validator: FileManagerFolderValidator(),
            appName: appName,
            logger: logger,
            icons: FileIconStore(provider: services.fileIcons),
            restoresOpenProjects: restoresOpenProjects
        )
    }

    /// Per window: its own pane sizes (read from the app-wide settings when created), tree, version control panel
    /// and terminal tabs. Shared: the services, the settings store and the login-shell environment.
    private static func workspaceRegistry(
        store: any SettingsStore,
        loader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        sessionProvider: SwiftTermSessionProvider,
        appearance: AppearanceSettingsViewModel,
        searchEverywhere: SearchEverywhereContext,
        logger: Logger
    ) -> WorkspaceRegistry {
        WorkspaceRegistry(store: store, logger: logger) { project in
            WorkspaceViewModel(
                project: project,
                layout: WorkspaceLayoutViewModel(store: store, saveDebounce: Timing.layoutSaveDebounce),
                environmentLoader: loader,
                services: services,
                terminal: TerminalTabsViewModel(
                    loader: loader, sessionProvider: sessionProvider, appearance: appearance,
                    projectRoot: project.url, logger: logger
                ),
                searchEverywhere: searchEverywhere
            )
        }
    }

    /// Search Everywhere's actions come from the app's real main menu, without the hidden alias items and the items
    /// that open Search Everywhere itself.
    private static func searchEverywhereContext(
        settingsNavigation: SettingsNavigationViewModel
    ) -> SearchEverywhereContext {
        let actions = MainMenuActionProvider(
            mainMenu: { NSApp.mainMenu },
            servicesMenu: { NSApp.servicesMenu },
            skippedIdentifiers: [CodeFontBiggerAlias.identifier, ChangesToolWindowAlias.identifier],
            skippedTitles: { SearchCommands.searchEverywhereItemTitles() }
        )
        return SearchEverywhereContext(actions: actions, settingsNavigation: settingsNavigation)
    }

    /// Double-⇧ opens Search Everywhere in the key project window (`SearchEverywhereOpener`).
    private static func doubleShiftMonitor(workspaces: WorkspaceRegistry) -> DoubleShiftMonitor {
        let opener = SearchEverywhereOpener(
            workspaces: { workspaces.openWorkspaces },
            keyWindow: { NSApp.keyWindow },
            modalWindow: { NSApp.modalWindow }
        )
        return DoubleShiftMonitor(
            installer: AppKitEventMonitorInstaller(),
            detector: DoubleShiftDetector(
                interval: Timing.doubleShiftInterval, now: { ProcessInfo.processInfo.systemUptime }
            ),
            onDoubleShift: { opener.open() }
        )
    }

    /// In-memory settings under tests (nothing is persisted), the user's defaults otherwise.
    private static func settingsStore(isUnderTest: Bool, logger: Logger) -> any SettingsStore {
        if isUnderTest {
            logger.info("Running under tests with in-memory settings; nothing is persisted")
            return InMemorySettingsStore(logger: logger)
        }
        // Composition root: the only place in the app that touches the process-wide defaults database.
        // Everything else receives it through the injected `SettingsStore`.
        return UserDefaultsSettingsStore(defaults: UserDefaults.standard, logger: logger)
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
        loggerFactory: LoggerFactory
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
        ))
    }

    private static func workspaceServices(
        runner: FoundationProcessRunner,
        store: any SettingsStore,
        loggerFactory: LoggerFactory,
        logger: Logger
    ) -> WorkspaceServices {
        let locator = PathExecutableLocator()
        return WorkspaceServices(
            lister: FileManagerDirectoryLister(loggerFactory: loggerFactory),
            watcher: FSEventsFileWatcher(loggerFactory: loggerFactory),
            fileInfo: FileManagerFileInfoProvider(),
            textFiles: FileManagerTextFileService(loggerFactory: loggerFactory),
            fileIcons: WorkspaceFileIconProvider(),
            settings: store,
            fileActions: FileActionServices(
                fileOperations: FileManagerFileOperator(loggerFactory: loggerFactory),
                revealer: WorkspaceFileRevealer(),
                opener: WorkspaceDefaultAppOpener(),
                pasteboard: GeneralPasteboardWriter()
            ),
            search: searchServices(loggerFactory: loggerFactory),
            makeGitServices: { environment in
                gitServices(runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory)
            },
            logger: logger
        )
    }

    /// Find in Files outside a repository and the Quick Open index (git source when available, else the walk).
    private static func searchServices(loggerFactory: LoggerFactory) -> SearchServices {
        let walk = FileManagerProjectEnumerator(loggerFactory: loggerFactory)
        return SearchServices(
            folderSearch: FileManagerContentSearcher(loggerFactory: loggerFactory),
            makeFileIndex: { gitEnumerator in
                ProjectFileIndex(gitEnumerator: gitEnumerator, walkEnumerator: walk, loggerFactory: loggerFactory)
            }
        )
    }

    /// `nonisolated`: called from the `@Sendable` factory once the shell environment is ready.
    private nonisolated static func gitServices(
        runner: FoundationProcessRunner,
        locator: PathExecutableLocator,
        environment: ShellEnvironment,
        loggerFactory: LoggerFactory
    ) -> GitServices {
        GitServices(
            status: CLIGitService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            ignore: CLIIgnoreChecker(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            contentSearch: GitGrepContentSearcher(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            fileEnumerator: GitLsFilesEnumerator(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            )
        )
    }

    /// The user-visible app name from the bundle (display name, then bundle name, then process name).
    private static func appName(from bundle: Bundle) -> String {
        let keys = ["CFBundleDisplayName", kCFBundleNameKey as String]
        for key in keys {
            if let name = bundle.object(forInfoDictionaryKey: key) as? String, !name.isEmpty {
                return name
            }
        }
        return ProcessInfo.processInfo.processName
    }
}
