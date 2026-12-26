import CoreKit
import FileSystemKit
import Foundation
import os
import ProcessKit
import TerminalUI

/// The composition root's workspaces: the registry's factory (one workspace per open project) and the services every
/// workspace shares. Split from `AppEnvironment.swift` (HUB-C, file length); no behaviour change.
extension AppEnvironment {
    /// Per window: its own pane sizes (read from the app-wide settings when created), tree, version control panel
    /// and terminal tabs. Shared: the services, the settings store and the login-shell environment.
    static func workspaceRegistry(
        store: any SettingsStore,
        loader: ShellEnvironmentLoader,
        services: WorkspaceServices,
        sessionProvider: any TerminalSessionProvider,
        appearance: AppearanceSettingsViewModel,
        searchEverywhere: SearchEverywhereContext,
        logger: Logger,
        loggerSubsystem: String,
        settingsErrors: SettingsErrorCenter,
        attention: TerminalAttentionCenter,
        secureInput: TerminalSecureInputCoordinator,
        scrollback: (any TerminalScrollbackStoring)?,
        openProjects: OpenProjectsLookup,
        updateResumes: UpdateRelaunchResumes? = nil,
        claudeLaunch: (any ClaudeLaunchSettingsProviding)? = nil
    ) -> WorkspaceRegistry {
        WorkspaceRegistry(store: store, logger: logger) { project in
            WorkspaceViewModel(
                project: project,
                layout: WorkspaceLayoutViewModel(store: store, saveDebounce: Timing.layoutSaveDebounce),
                environmentLoader: loader,
                services: services,
                terminal: connected(TerminalTabsViewModel(
                    loader: loader, sessionProvider: sessionProvider, appearance: appearance,
                    projectRoot: project.url, logger: logger,
                    aiSession: AISessionServices(
                        toolLocator: services.aiToolLocator, settings: store, announcer: services.announcer,
                        openProjects: { openProjects.urls }, claudeLaunch: claudeLaunch
                    ),
                    memory: .live(store: store, scrollback: scrollback, updateResumes: updateResumes),
                    newTabPlacement: .live(store: store),
                    shellIntegration: {
                        store.value(for: AppSettings.terminalShellIntegration) ? loader.shellIntegrationResult : nil
                    },
                    loggerSubsystem: loggerSubsystem
                ), to: attention, secureInput: secureInput),
                searchEverywhere: searchEverywhere,
                settingsErrors: settingsErrors
            )
        }
    }

    static func workspaceServices(
        isUnderTest: Bool,
        runner: FoundationProcessRunner,
        store: any SettingsStore,
        trust: RepositoryTrustViewModel,
        loggerFactory: LoggerFactory,
        logger: Logger
    ) -> WorkspaceServices {
        let locator = PathExecutableLocator()
        var services = WorkspaceServices(
            lister: FileManagerDirectoryLister(loggerFactory: loggerFactory),
            watcher: FSEventsFileWatcher(loggerFactory: loggerFactory),
            fileInfo: FileManagerFileInfoProvider(),
            textFiles: FileManagerTextFileService(loggerFactory: loggerFactory),
            previews: previewServices(isUnderTest: isUnderTest, clipboardName: clipboardName(bundle: .main)),
            fileIcons: WorkspaceFileIconProvider(),
            settings: store,
            fileActions: FileActionServices(
                fileOperations: fileOperations(isUnderTest: isUnderTest, loggerFactory: loggerFactory),
                importer: fileImporter(isUnderTest: isUnderTest, loggerFactory: loggerFactory),
                revealer: WorkspaceFileRevealer(),
                opener: WorkspaceDefaultAppOpener(),
                pasteboard: GeneralPasteboardWriter(name: clipboardName(bundle: .main))
            ),
            search: searchServices(loggerFactory: loggerFactory),
            makeGitServices: { environment in
                gitServices(
                    runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory,
                    trust: trust
                )
            },
            aiToolLocator: LoginShellAIToolLocator(
                executableLocator: locator, runner: runner, logger: loggerFactory.logger(for: .processKit)
            ),
            announcer: ProjectRailAccessibilityAnnouncer(),
            run: runServices(loggerFactory: loggerFactory),
            logger: logger
        )
        services.folderWatcher = VnodeFolderWatcher(loggerFactory: loggerFactory)
        return services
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
}
