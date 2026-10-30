import CoreKit
import Foundation
@testable import Kite
import os

/// A workspace wired to fakes only.
@MainActor
struct WorkspaceFixture {
    static let logger = Logger(subsystem: "kite.tests", category: "WorkspaceFixture")

    let lister = FakeDirectoryLister()
    let watcher: FakeFileWatcher
    let git: FakeGitService
    let ignore = FakeIgnoreChecker()
    let provider = FakeShellEnvironmentProvider()
    let store = FakeSettingsStore()
    let sessionProvider = FakeTerminalSessionProvider()
    let fileInfo: FakeFileInfoProvider
    let textFiles = FakeTextFileService()
    let fileIcons: any FileIconProviding
    let fileOperator = FakeFileOperator()
    let revealer = FakeFileRevealer()
    let opener = FakeDefaultAppOpener()
    let pasteboard = FakePasteboardWriter()

    init(
        gitResult: Result<GitRepositoryStatus, GitError> = .failure(.notARepository),
        watcher: FakeFileWatcher = FakeFileWatcher(),
        fileInfo: FakeFileInfoProvider = FakeFileInfoProvider(),
        fileIcons: any FileIconProviding = FakeFileIconProvider()
    ) {
        self.fileIcons = fileIcons
        git = FakeGitService(result: gitResult)
        self.watcher = watcher
        self.fileInfo = fileInfo
    }

    var services: WorkspaceServices {
        let gitServices = GitServices(status: git, ignore: ignore)
        return WorkspaceServices(
            lister: lister,
            watcher: watcher,
            fileInfo: fileInfo,
            textFiles: textFiles,
            fileIcons: fileIcons,
            settings: store,
            fileActions: FileActionServices(
                fileOperations: fileOperator, revealer: revealer, opener: opener, pasteboard: pasteboard
            ),
            makeGitServices: { _ in gitServices },
            logger: Self.logger
        )
    }

    /// A workspace over `project`. `terminal` defaults to a terminal VM over fake sessions sharing the same loader.
    func makeWorkspace(
        project: URL,
        loader: ShellEnvironmentLoader? = nil,
        terminal: TerminalTabsViewModel? = nil
    ) -> WorkspaceViewModel {
        let loader = loader ?? ShellEnvironmentLoader(provider: provider)
        return WorkspaceViewModel(
            project: Project(url: project),
            layout: WorkspaceLayoutViewModel(store: store, saveDebounce: .zero),
            environmentLoader: loader,
            services: services,
            terminal: terminal ?? TerminalTabsViewModel(
                loader: loader, sessionProvider: sessionProvider,
                appearance: AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier()),
                projectRoot: project, logger: Self.logger
            )
        )
    }
}
