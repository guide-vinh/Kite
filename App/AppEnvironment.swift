import CoreKit
import FileSystemKit
import Foundation
import GitKit
import os
import ProcessKit

/// The composition root: the one place where services and view models are built and wired together.
@MainActor
final class AppEnvironment {
    /// Identifier of the single main window scene.
    static let mainWindowID = "main"

    let appName: String
    let projectPicker: ProjectPickerViewModel
    /// The settings store every service and view model receives. Read-only; exposed for tests.
    let settingsStore: any SettingsStore
    /// The login-shell environment, resolved once per app run (`start()`), shared by git and the terminal.
    let shellEnvironmentLoader: ShellEnvironmentLoader

    init(bundle: Bundle = .main, processEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        let appName = Self.appName(from: bundle)
        let subsystem = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let loggerFactory = LoggerFactory(subsystem: subsystem)
        let logger = loggerFactory.logger(for: .app)
        let isUnderTest = processEnvironment[LaunchEnvironment.underTestKey] == LaunchEnvironment.enabledValue
        if isUnderTest {
            logger.info("Running under tests with in-memory settings; nothing is persisted")
            settingsStore = InMemorySettingsStore(logger: logger)
        } else {
            // Composition root: the only place in the app that touches the process-wide defaults database.
            // Everything else receives it through the injected `SettingsStore`.
            settingsStore = UserDefaultsSettingsStore(defaults: UserDefaults.standard, logger: logger)
        }
        let store = settingsStore
        let runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        let loader = Self.shellEnvironmentLoader(
            runner: runner, processEnvironment: processEnvironment, loggerFactory: loggerFactory
        )
        shellEnvironmentLoader = loader
        let services = Self.workspaceServices(
            runner: runner, store: store, loggerFactory: loggerFactory, logger: logger
        )
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: Timing.layoutSaveDebounce)
        self.appName = appName
        projectPicker = ProjectPickerViewModel(
            store: store,
            picker: OpenPanelFolderPicker(),
            validator: FileManagerFolderValidator(),
            appName: appName,
            logger: logger,
            restoresLastProject: !isUnderTest,
            makeWorkspace: { project in
                WorkspaceViewModel(project: project, layout: layout, environmentLoader: loader, services: services)
            }
        )
    }

    /// Resolves the login-shell environment once. Called from the window's `.task` at launch, so constructing
    /// an `AppEnvironment` (e.g. in tests) never spawns the user's shell.
    func start() async {
        await shellEnvironmentLoader.load()
    }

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
            baseEnvironment: processEnvironment,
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
            settings: store,
            makeGitServices: { environment in
                GitServices(
                    status: CLIGitService(
                        runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
                    ),
                    ignore: CLIIgnoreChecker(
                        runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
                    )
                )
            },
            logger: logger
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
