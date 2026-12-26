import CoreKit
import FileSystemKit
import Foundation
import GitKit
@testable import Kite
import os
import ProcessKit

/// A workspace wired to the REAL kits (FileManager lister, git CLI and, unless a test passes its own watcher, the
/// FSEvents watcher) over a temporary repository.
@MainActor
struct LiveWorkspace {
    let workspace: WorkspaceViewModel
    let store = FakeSettingsStore()
    /// Stands in for the Trash: no test on this workspace reaches the real one.
    let files: TemporaryTrashFileOperator

    /// - Parameter folderWatcher: the direct watch of the open folders; `nil`: none.
    init(
        repository: TemporaryGitRepository, loggerFactory: LoggerFactory, watcher: (any FileWatcher)? = nil,
        folderWatcher: (any FolderWatcher)? = nil
    ) {
        files = TemporaryTrashFileOperator(base: FileManagerFileOperator(loggerFactory: loggerFactory))
        var services = Self.services(
            store: store, loggerFactory: loggerFactory,
            watcher: watcher ?? FSEventsFileWatcher(loggerFactory: loggerFactory), files: files
        )
        services.folderWatcher = folderWatcher
        let loader = ShellEnvironmentLoader(provider: FakeShellEnvironmentProvider(environment: repository.environment))
        workspace = WorkspaceViewModel(
            project: Project(url: repository.root),
            layout: WorkspaceLayoutViewModel(store: store, saveDebounce: .zero),
            environmentLoader: loader,
            services: services,
            terminal: TerminalTabsViewModel(
                loader: loader, sessionProvider: FakeTerminalSessionProvider(),
                appearance: AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier()),
                projectRoot: repository.root, logger: loggerFactory.logger(for: .app),
                aiSession: .inert(settings: store)
            ),
            searchEverywhere: SearchEverywhereContext(
                actions: FakeMenuActionProvider(), settingsNavigation: SettingsNavigationViewModel()
            )
        )
    }

    /// The real services over `store`, with `watcher`.
    static func services(
        store: FakeSettingsStore,
        loggerFactory: LoggerFactory,
        watcher: any FileWatcher,
        files: any FileOperating
    ) -> WorkspaceServices {
        WorkspaceServices(
            lister: FileManagerDirectoryLister(loggerFactory: loggerFactory),
            watcher: watcher,
            fileInfo: FileManagerFileInfoProvider(),
            textFiles: FileManagerTextFileService(loggerFactory: loggerFactory),
            previews: EditorPreviewServices(images: FakeImageFileLoader(), externalURLs: FakeExternalURLOpener()),
            fileIcons: FakeFileIconProvider(),
            settings: store,
            fileActions: FileActionServices(
                fileOperations: files,
                importer: FileManagerFileImporter(loggerFactory: loggerFactory) { _ in
                    throw CocoaError(.fileWriteNoPermission) // No test on this workspace reaches the real Trash.
                },
                revealer: FakeFileRevealer(),
                opener: FakeDefaultAppOpener(),
                pasteboard: FakePasteboardWriter()
            ),
            search: searchServices(loggerFactory: loggerFactory),
            makeGitServices: { environment in
                gitServices(environment: environment, loggerFactory: loggerFactory)
            },
            aiToolLocator: FakeAIToolLocator(),
            announcer: FakeProjectRailAnnouncer(),
            run: AppEnvironment.runServices(loggerFactory: loggerFactory),
            logger: loggerFactory.logger(for: .app)
        )
    }

    /// The real git CLI services in `environment`.
    nonisolated static func gitServices(environment: ShellEnvironment, loggerFactory: LoggerFactory) -> GitServices {
        let runner = FoundationProcessRunner(logger: loggerFactory.logger(for: .processKit))
        let locator = PathExecutableLocator()
        return GitServices(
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
            ),
            branches: CLIGitBranchService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            diff: CLIGitDiffService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            index: CLIGitIndexService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            commit: CLIGitCommitService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            snapshot: CLIGitSnapshotService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            ),
            worktrees: CLIGitWorktreeService(
                runner: runner, locator: locator, environment: environment, loggerFactory: loggerFactory
            )
        )
    }

    /// The real search services (folder walk searcher, project index).
    static func searchServices(loggerFactory: LoggerFactory) -> SearchServices {
        let walk = FileManagerProjectEnumerator(loggerFactory: loggerFactory)
        return SearchServices(folderSearch: FileManagerContentSearcher(loggerFactory: loggerFactory)) { git in
            ProjectFileIndex(gitEnumerator: git, walkEnumerator: walk, loggerFactory: loggerFactory)
        }
    }

    /// Names of the root folder's visible rows.
    var rootNames: Set<String> {
        Set(workspace.tree.rows.filter { $0.depth == 0 }.map(\.node.name))
    }

    /// Paths in the git panel's Untracked section (empty unless a status is shown).
    var untrackedPaths: Set<String> {
        guard case let .ready(presentation) = workspace.git.state else { return [] }
        let untracked = presentation.sections.first { $0.kind == .untracked }
        return Set(untracked?.rows.map(\.path) ?? [])
    }

    var hasStatus: Bool {
        if case .ready = workspace.git.state {
            return true
        }
        return false
    }
}
