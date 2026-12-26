import CoreKit
import Foundation
@testable import Kite
import os
import ProcessKit

/// A workspace wired to fakes only.
@MainActor
struct WorkspaceFixture {
    static let logger = Logger(subsystem: "kite.tests", category: "WorkspaceFixture")

    let lister = FakeDirectoryLister()
    let watcher: FakeFileWatcher
    let git: FakeGitService
    /// The branch popup's service.
    let branches = FakeBranchService()
    /// Staging and discarding in the Changes panel.
    let index = FakeGitIndexService()
    let commit = FakeGitCommitService()
    /// The discard card's line counts.
    let diff = FakeGitDiffService()
    /// AI session baselines and "This session" (G2).
    let snapshots = FakeGitSnapshotService()
    /// Linked worktrees and "Against <base>" (G5-C); not a repository unless scripted, no base.
    let worktrees = FakeWorktreeService(context: .failure(.notARepository))
    let ignore = FakeIgnoreChecker()
    /// The trust step (GITTRUST) of the git services; `nil`: user actions run without asking.
    var trust: RepositoryTrustGate?
    let provider = FakeShellEnvironmentProvider()
    let store = FakeSettingsStore()
    let sessionProvider = FakeTerminalSessionProvider()
    let fileInfo: FakeFileInfoProvider
    let textFiles = FakeTextFileService()
    /// The image and Markdown previews' image decoder and external link opener.
    let images = FakeImageFileLoader()
    let externalURLs = FakeExternalURLOpener()
    /// The terminal image viewer's Quick Look (G11).
    let quickLook = FakeQuickLookPresenter()
    let fileIcons: any FileIconProviding
    let fileOperator = FakeFileOperator()
    /// What a drop on the file tree copies with.
    let importer = FakeFileImporter()
    let revealer = FakeFileRevealer()
    let opener = FakeDefaultAppOpener()
    let pasteboard = FakePasteboardWriter()
    /// What VoiceOver was told (a commit's success).
    let announcer = FakeProjectRailAnnouncer()
    /// The Quick Open index every workspace of this fixture gets (unless `search` is given).
    let fileIndex = FakeFileIndex()
    /// The terminals' command history (FR-TERM-20) every workspace of this fixture shares.
    let commandHistory = FakeCommandHistoryStore()
    /// The Run segment's task detection (step 47): scripted tasks, counted calls.
    let taskDetector = FakeProjectTaskDetector()
    /// Find in Files inside a repository (`git grep`) and outside one (the walk), unless replaced.
    let gitSearcher: any ContentSearching
    let folderSearcher = FakeContentSearcher()
    /// The `git ls-files` stand-in handed to the index factory once git is available.
    let gitEnumerator = FakeProjectEnumerator(name: "git")
    /// The names of the git enumerators the index factory received (`"none"` for `nil`), in call order.
    let indexFactoryCalls = OSAllocatedUnfairLock<[String]>(initialState: [])
    /// Real search services (snapshot evidence); `nil` uses the fakes above.
    private let search: SearchServices?
    /// A real text file service (snapshot evidence: the Find in Files preview reads real files); `nil` uses
    /// `textFiles`.
    private let textFileService: (any TextFileServicing)?

    init(
        gitResult: Result<GitRepositoryStatus, GitError> = .failure(.notARepository),
        watcher: FakeFileWatcher = FakeFileWatcher(),
        fileInfo: FakeFileInfoProvider = FakeFileInfoProvider(),
        fileIcons: any FileIconProviding = FakeFileIconProvider(),
        search: SearchServices? = nil,
        gitSearcher: any ContentSearching = FakeContentSearcher(),
        textFileService: (any TextFileServicing)? = nil
    ) {
        self.fileIcons = fileIcons
        git = FakeGitService(result: gitResult)
        self.watcher = watcher
        self.fileInfo = fileInfo
        self.search = search
        self.gitSearcher = gitSearcher
        self.textFileService = textFileService
    }

    var services: WorkspaceServices {
        let gitServices = GitServices(
            status: git, ignore: ignore, contentSearch: gitSearcher, fileEnumerator: gitEnumerator,
            branches: branches, diff: diff, index: index, commit: commit, snapshot: snapshots,
            worktrees: worktrees, trust: trust
        )
        return WorkspaceServices(
            lister: lister,
            watcher: watcher,
            fileInfo: fileInfo,
            textFiles: textFileService ?? textFiles,
            previews: EditorPreviewServices(images: images, externalURLs: externalURLs, quickLook: quickLook),
            fileIcons: fileIcons,
            settings: store,
            fileActions: FileActionServices(
                fileOperations: fileOperator, importer: importer, revealer: revealer, opener: opener,
                pasteboard: pasteboard
            ),
            search: search ?? fakeSearchServices,
            makeGitServices: { _ in gitServices },
            aiToolLocator: FakeAIToolLocator(),
            announcer: announcer,
            run: RunServices(
                detector: taskDetector, parser: BuildOutputProblemParser(),
                manifests: RunManifestProbe(names: AppEnvironment.runManifestNames),
                locations: ProblemLocationResolver()
            ),
            logger: Self.logger,
            commandHistory: commandHistory
        )
    }

    private var fakeSearchServices: SearchServices {
        let index = fileIndex
        let calls = indexFactoryCalls
        return SearchServices(folderSearch: folderSearcher) { enumerator in
            let name = (enumerator as? FakeProjectEnumerator)?.name ?? "none"
            calls.withLock { $0.append(name) }
            return index
        }
    }

    /// A workspace over `project`. `terminal` defaults to a terminal VM over fake sessions sharing the same loader;
    /// `searchEverywhere` to a context over a fake menu with no actions.
    func makeWorkspace(
        project: URL,
        loader: ShellEnvironmentLoader? = nil,
        terminal: TerminalTabsViewModel? = nil,
        searchEverywhere: SearchEverywhereContext? = nil,
        branchClock: BranchPopupClock = .system,
        folderWatcher: (any FolderWatcher)? = nil
    ) -> WorkspaceViewModel {
        var services = services
        services.folderWatcher = folderWatcher
        let loader = loader ?? ShellEnvironmentLoader(provider: provider)
        return WorkspaceViewModel(
            project: Project(url: project),
            layout: WorkspaceLayoutViewModel(store: store, saveDebounce: .zero),
            environmentLoader: loader,
            services: services,
            terminal: terminal ?? TerminalTabsViewModel(
                loader: loader, sessionProvider: sessionProvider,
                appearance: AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier()),
                projectRoot: project, logger: Self.logger,
                aiSession: .inert(settings: store)
            ),
            searchEverywhere: searchEverywhere ?? SearchEverywhereContext(
                actions: FakeMenuActionProvider(), settingsNavigation: SettingsNavigationViewModel()
            ),
            branchClock: branchClock
        )
    }
}
