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
    let fileInfo: FakeFileInfoProvider

    init(
        gitResult: Result<GitRepositoryStatus, GitError> = .failure(.notARepository),
        watcher: FakeFileWatcher = FakeFileWatcher(),
        fileInfo: FakeFileInfoProvider = FakeFileInfoProvider()
    ) {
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
            settings: store,
            makeGitServices: { _ in gitServices },
            logger: Self.logger
        )
    }

    func makeWorkspace(project: URL, loader: ShellEnvironmentLoader? = nil) -> WorkspaceViewModel {
        WorkspaceViewModel(
            project: Project(url: project),
            layout: WorkspaceLayoutViewModel(store: store, saveDebounce: .zero),
            environmentLoader: loader ?? ShellEnvironmentLoader(provider: provider),
            services: services
        )
    }
}
