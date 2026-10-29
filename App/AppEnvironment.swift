import CoreKit
import Foundation
import os
import ProcessKit
import TerminalKit

/// The composition root: the one place where services and view models are built and wired together.
@MainActor
final class AppEnvironment {
    /// Identifier of the single main window scene.
    static let mainWindowID = "main"

    let appName: String
    let projectPicker: ProjectPickerViewModel
    /// The settings store every service and view model receives. Read-only; exposed for tests.
    let settingsStore: any SettingsStore
    /// The login-shell environment, resolved once per app run (started here) and shared by every workspace.
    let shellEnvironment: ShellEnvironmentLoader

    init(bundle: Bundle = .main, processEnvironment: [String: String] = ProcessInfo.processInfo.environment) {
        let appName = Self.appName(from: bundle)
        let subsystem = bundle.bundleIdentifier ?? ProcessInfo.processInfo.processName
        let logger = LoggerFactory(subsystem: subsystem).logger(for: .app)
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
        let loggerFactory = LoggerFactory(subsystem: subsystem)
        let loader = Self.makeShellEnvironmentLoader(
            processEnvironment: ProcessInfo.processInfo.environment,
            loggerFactory: loggerFactory
        )
        shellEnvironment = loader
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: Timing.layoutSaveDebounce)
        let sessionProvider = SwiftTermSessionProvider(loggerFactory: loggerFactory)
        self.appName = appName
        projectPicker = ProjectPickerViewModel(
            store: store,
            picker: OpenPanelFolderPicker(),
            validator: FileManagerFolderValidator(),
            appName: appName,
            logger: logger,
            restoresLastProject: !isUnderTest,
            makeWorkspace: { project in
                let terminal = TerminalTabsViewModel(
                    loader: loader,
                    sessionProvider: sessionProvider,
                    settings: store,
                    projectRoot: project.url,
                    logger: logger
                )
                return WorkspaceViewModel(project: project, layout: layout, terminal: terminal)
            }
        )
        Task {
            await loader.load()
        }
    }

    /// The real login-shell environment loader. Only the shell path and failure reasons are logged, never values.
    ///
    /// `processEnvironment` is the app's real environment (`$SHELL`, base variables), not the launch flags.
    private static func makeShellEnvironmentLoader(
        processEnvironment: [String: String],
        loggerFactory: LoggerFactory
    ) -> ShellEnvironmentLoader {
        let processLogger = loggerFactory.logger(for: .processKit)
        let provider = LoginShellEnvironmentProvider(
            runner: FoundationProcessRunner(logger: processLogger),
            shellResolver: LoginShellResolver(
                environment: processEnvironment,
                accountShellPath: { LoginShellResolver.accountShellPath() }
            ),
            baseEnvironment: processEnvironment,
            logger: processLogger
        )
        return ShellEnvironmentLoader(provider: provider)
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
