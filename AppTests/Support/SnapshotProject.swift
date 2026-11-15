import CoreKit
import Foundation
@testable import Kite
import os

/// A project picker and workspace registry with one sample project, wired to fakes only (for snapshot evidence): a
/// small file tree, file infos, a scripted git result, a shell environment (optionally held back) and queued terminal
/// sessions. Render the opened workspace with `ProjectWindowContent(viewModel:)`.
@MainActor
struct SnapshotProject {
    nonisolated static let root = URL(filePath: "/Developer/Kite", directoryHint: .isDirectory)
    static let packages = root.appending(path: "Packages", directoryHint: .isDirectory)
    static let selectedFile = root.appending(path: "project.yml", directoryHint: .notDirectory)
    /// A binary file (not listed in the tree) for the binary notice over Get Info; `project.yml` is text.
    static let binaryFile = root.appending(path: "AppIcon.png", directoryHint: .notDirectory)
    static let binaryFileSize: Int64 = 48213
    /// The file of the diff renders (`GitDiffSnapshotTests`).
    static let diffFile = root.appending(path: GitChangesSample.wordCounter, directoryHint: .notDirectory)
    /// A long name for the tree's tail truncation and the Get Info title wrap.
    static let longFile = root.appending(
        path: "ProjectCommandsCloseCommandRouterIntegrationTests.swift",
        directoryHint: .notDirectory
    )

    /// A short XcodeGen spec: `project.yml`'s text in every render (`showsProjectYAML()`, called by `init`); without it
    /// the fake text service would load the file as binary (Get Info under the binary notice).
    static let projectYAML = """
    name: Kite
    options:
      bundleIdPrefix: app.kite
      deploymentTarget:
        macOS: "14.0"
    settings:
      SWIFT_VERSION: "6.0"
      SWIFT_STRICT_CONCURRENCY: complete
    targets:
      Kite:
        type: application
        platform: macOS
        sources: [App]
        dependencies:
          - package: CoreKit
          - package: GitKit
          - package: TerminalKit
    """

    /// The watcher failure as the app reports it for the sample project (FR-TREE-10: banner with Retry).
    nonisolated static var watchFailure: WatchFailure {
        WatchFailure(root: root, error: .watchFailed(root))
    }

    /// The design's project.yml size ("1.8 KB (1,842 bytes)").
    static let selectedFileSize: Int64 = 1842
    /// The design's "Today at 10:42": 10:42 today on the machine's clock (render evidence only; no test asserts it).
    static var todayAt1042: Date {
        Calendar.current.date(bySettingHour: 10, minute: 42, second: 0, of: .now) ?? .now
    }

    let fixture: WorkspaceFixture
    let environmentProvider: FakeShellEnvironmentProvider
    let picker: ProjectPickerViewModel
    let workspaces: WorkspaceRegistry

    init(
        gitResult: Result<GitRepositoryStatus, GitError>,
        environment: ShellEnvironment = FakeShellEnvironmentProvider.sample,
        holdsEnvironment: Bool = false,
        sessions: [FakeTerminalSession] = [],
        extraInfos: [URL: FileInfo] = [:],
        branchClock: BranchPopupClock = .system
    ) {
        let fileInfo = FakeFileInfoProvider(infos: extraInfos.merging([
            Self.selectedFile: FileInfo(
                url: Self.selectedFile, isDirectory: false, size: Self.selectedFileSize,
                modificationDate: Self.todayAt1042
            ),
            Self.longFile: FileInfo(url: Self.longFile, isDirectory: false, size: 18432, modificationDate: nil),
            Self.diffFile: FileInfo(url: Self.diffFile, isDirectory: false, size: 1000, modificationDate: nil),
            Self.binaryFile: FileInfo(
                url: Self.binaryFile, isDirectory: false, size: Self.binaryFileSize, modificationDate: Self.todayAt1042
            ),
        ]) { extra, _ in extra })
        // Real system icons, so the evidence shows what the app shows.
        let fixture = WorkspaceFixture(gitResult: gitResult, fileInfo: fileInfo, fileIcons: WorkspaceFileIconProvider())
        fixture.sessionProvider.queued = sessions
        let provider = FakeShellEnvironmentProvider(environment: environment, suspendsUntilReleased: holdsEnvironment)
        let loader = ShellEnvironmentLoader(provider: provider)
        self.fixture = fixture
        environmentProvider = provider
        picker = ProjectPickerViewModel(
            store: fixture.store,
            picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: [Self.root]),
            appName: "Kite",
            logger: WorkspaceFixture.logger,
            restoresOpenProjects: false
        )
        workspaces = WorkspaceRegistry(store: fixture.store, logger: WorkspaceFixture.logger) {
            fixture.makeWorkspace(project: $0.url, loader: loader, branchClock: branchClock)
        }
        // UX2 binary check: `project.yml` is text in every render, so it never shows "Binary file — not shown in the
        // editor" (the fake service's default load is binary); `binaryFile` is the binary one.
        showsProjectYAML()
        fixture.textFiles.setLoad(.success(.binary(size: Self.binaryFileSize)), for: Self.binaryFile)
    }

    /// `project.yml` holds `projectYAML` (UTF-8 text), so selecting it shows the YAML in the editor.
    func showsProjectYAML() {
        fixture.textFiles.setText(
            Self.projectYAML, at: Self.selectedFile, fingerprint: FakeTextFileService.fingerprint(Self.selectedFileSize)
        )
    }

    /// Fills the fake tree and opens the project; returns its workspace.
    func open() async -> WorkspaceViewModel? {
        let root = Self.root
        await fixture.lister.setChildren([
            FileNodeFactory.folder("App", in: root),
            FileNodeFactory.folder("docs", in: root),
            FileNodeFactory.folder("Packages", in: root),
            FileNode(
                url: root.appending(path: "Kite.xcodeproj", directoryHint: .isDirectory),
                name: "Kite.xcodeproj", isDirectory: true, isHidden: false, isSymlink: false, isPackage: true
            ),
            FileNodeFactory.file("Makefile", in: root),
            FileNodeFactory.file(Self.longFile.lastPathComponent, in: root),
            FileNodeFactory.file("WorkspaceSplitCoordinatorLayoutPersistenceTests.swift", in: root),
            FileNodeFactory.file("project.yml", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        await fixture.lister.setChildren(
            ["CoreKit", "GitKit", "TerminalKit"].map { FileNodeFactory.folder($0, in: Self.packages) },
            of: Self.packages
        )
        let coreKit = Self.packages.appending(path: "CoreKit", directoryHint: .isDirectory)
        await fixture.lister.setChildren([
            FileNodeFactory.folder("Sources", in: coreKit),
            FileNodeFactory.file("Package.swift", in: coreKit),
            FileNodeFactory.file("README.md", in: coreKit),
        ], of: coreKit)
        guard let project = await picker.open(root, reportingTo: nil) else {
            return nil
        }
        return workspaces.workspace(for: project)
    }

    /// Expands `Packages` in the tree once the root is listed (and `Packages/CoreKit` with `nested`).
    func expandPackages(in workspace: WorkspaceViewModel, nested: Bool = false) async {
        _ = await Poll.until { workspace.tree.isRootLoaded }
        for name in nested ? ["Packages", "CoreKit"] : ["Packages"] {
            guard let node = workspace.tree.rows.first(where: { $0.node.name == name })?.node else {
                return
            }
            await workspace.tree.toggleExpansion(of: node)
        }
    }

    /// Ends the sample: releases a held environment and closes the workspace.
    func close() async {
        await environmentProvider.release()
        workspaces.close(Self.root)
    }
}
