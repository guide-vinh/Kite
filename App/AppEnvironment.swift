import CoreKit
import Foundation
import os

/// The composition root: the one place where services and view models are built and wired together.
@MainActor
final class AppEnvironment {
    /// Identifier of the single main window scene.
    static let mainWindowID = "main"

    let appName: String
    let projectPicker: ProjectPickerViewModel
    /// The settings store every service and view model receives. Read-only; exposed for tests.
    let settingsStore: any SettingsStore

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
        let layout = WorkspaceLayoutViewModel(store: store, saveDebounce: Timing.layoutSaveDebounce)
        self.appName = appName
        projectPicker = ProjectPickerViewModel(
            store: store,
            picker: OpenPanelFolderPicker(),
            validator: FileManagerFolderValidator(),
            appName: appName,
            logger: logger,
            restoresLastProject: !isUnderTest,
            makeWorkspace: { project in WorkspaceViewModel(project: project, layout: layout) }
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
