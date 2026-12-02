import AppKit
import CoreKit
import Foundation
@testable import Kite
import os
import SwiftUI
import Testing

/// The website's home hero (brief 41 C): the real project window at `BranchSnapshotWindow.windowSize` (1440 × 900,
/// 16:10) over fakes only, showing an invented project, Quillnote: a small Swift package with `Sources` expanded,
/// three changed files, `NoteStore.swift` open, and a rail of invented neighbour projects.
@MainActor
struct WebsiteSnapshotWindow {
    nonisolated static let root = URL(filePath: "/Developer/Quillnote", directoryHint: .isDirectory)
    nonisolated static let sources = root.appending(path: "Sources", directoryHint: .isDirectory)
    nonisolated static let openFile = sources.appending(path: "NoteStore.swift", directoryHint: .notDirectory)
    static let neighbours = ["harbor-api", "field-notes", "tidepool", "dotfiles"].map {
        URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
    }

    private nonisolated static let branch = "feature/note-search"

    /// `feature/note-search`, one commit ahead; the three changes `WebsiteSnapshotSample.shellText` lists.
    nonisolated static var status: GitRepositoryStatus {
        GitStatusFactory.status(
            head: .branch(name: branch, oid: "4f1c2a9e7b3d"),
            aheadBehind: GitAheadBehind(ahead: 1, behind: 0),
            changes: [
                GitStatusFactory.change("Package.swift", worktree: .modified),
                GitStatusFactory.change("Sources/NoteStore.swift", worktree: .modified),
                GitStatusFactory.change("Sources/SearchIndex.swift", index: .added),
            ],
            root: root
        )
    }

    let fixture: WorkspaceFixture
    let workspace: WorkspaceViewModel
    let window: NSWindow
    private let picker: ProjectPickerViewModel
    private let workspaces: WorkspaceRegistry
    private let rail: ProjectRailViewModel

    /// - Parameters:
    ///   - sessions: the terminal's tabs, in order.
    ///   - sidebarTab: the sidebar's tool window (the README renders show Changes).
    ///   - bottomPanelHeight: the stored terminal panel height; `nil` keeps the default.
    ///   - size: the window's size.
    ///   - projectIcons: the rail's project icons; `nil` shows every project's initials.
    init?(
        appearance: NSAppearance.Name, sessions: [FakeTerminalSession], sidebarTab: SidebarTab = .files,
        bottomPanelHeight: Double? = nil, size: NSSize = BranchSnapshotWindow.windowSize,
        projectIcons: ProjectIconStore? = nil
    ) async {
        let bytes = Int64(WebsiteSnapshotSample.swiftSource.utf8.count)
        let fileInfo = FakeFileInfoProvider(infos: [
            Self.openFile: FileInfo(url: Self.openFile, isDirectory: false, size: bytes, modificationDate: nil),
        ])
        let fixture = WorkspaceFixture(
            gitResult: .success(Self.status), fileInfo: fileInfo, fileIcons: WorkspaceFileIconProvider()
        )
        fixture.sessionProvider.queued = sessions
        fixture.store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        fixture.store.set(sidebarTab, for: AppSettings.sidebarToolWindow)
        if let bottomPanelHeight {
            fixture.store.set(bottomPanelHeight, for: AppSettings.bottomPanelHeight)
        }
        let loader = ShellEnvironmentLoader(provider: FakeShellEnvironmentProvider(
            environment: FakeShellEnvironmentProvider.sample
        ))
        self.fixture = fixture
        picker = ProjectPickerViewModel(
            store: fixture.store, picker: FakeFolderPicker(),
            validator: FakeFolderValidator(directories: [Self.root]), appName: "Kite",
            logger: WorkspaceFixture.logger, restoresOpenProjects: false
        )
        workspaces = WorkspaceRegistry(store: fixture.store, logger: WorkspaceFixture.logger) {
            fixture.makeWorkspace(project: $0.url, loader: loader, branchClock: BranchSnapshotWindow.clock)
        }
        let rail = Self.makeRail()
        self.rail = rail
        await Self.fillTree(fixture.lister)
        guard let project = await picker.open(Self.root, reportingTo: nil) else {
            return nil
        }
        let workspace = workspaces.workspace(for: project)
        self.workspace = workspace
        rail.startPolling()
        _ = await Poll.until { (rail.poller?.roundCount ?? 0) >= 1 }
        window = SnapshotRenderer.window(
            with: Self.content(workspace, rail: rail, icons: projectIcons), appearance: appearance, size: size
        )
        _ = await Poll.until { workspace.gitServices != nil && workspace.branchLine != nil }
        _ = await Poll.until { workspace.tree.isRootLoaded }
    }

    /// Expands `Sources` and opens `NoteStore.swift` in an editor tab.
    func openSourceFile() async throws {
        let node = try #require(workspace.tree.rows.first { $0.node.name == "Sources" }?.node)
        await workspace.tree.toggleExpansion(of: node)
        fixture.textFiles.setText(
            WebsiteSnapshotSample.swiftSource, at: Self.openFile, fingerprint: FakeTextFileService.fingerprint(1)
        )
        // Straight to the editor, not through the tree's selection: the offscreen renderer draws the native list
        // selection black in dark mode (see `SnapshotChanges`), which the app never shows.
        await workspace.editorTabs.open(Self.openFile, mode: .permanent)
    }

    func close() async {
        rail.poller?.stop()
        workspaces.close(Self.root)
        window.close()
    }

    private static func content(
        _ workspace: WorkspaceViewModel, rail: ProjectRailViewModel, icons: ProjectIconStore?
    ) -> some View {
        let store = FakeSettingsStore()
        store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        store.set(UITextSize.medium, for: AppSettings.uiTextSize)
        let settings = AppearanceSettingsViewModel(store: store, appearanceApplier: FakeAppearanceApplier())
        return ProjectWindowContent(viewModel: workspace)
            .environment(\.projectRail, rail)
            .environment(\.projectIcons, icons)
            .environment(\.motionClock, BranchSnapshotWindow.motionClock)
            .environment(\.controlActiveState, .key)
            .environment(\.locale, Locale(identifier: "en"))
            .appTheme(settings)
    }

    private static func fillTree(_ lister: FakeDirectoryLister) async {
        await lister.setChildren([
            FileNodeFactory.folder("Sources", in: root),
            FileNodeFactory.folder("Tests", in: root),
            FileNodeFactory.folder("docs", in: root),
            FileNodeFactory.file("Package.swift", in: root),
            FileNodeFactory.file("README.md", in: root),
        ], of: root)
        await lister.setChildren([
            FileNodeFactory.folder("Models", in: sources),
            FileNodeFactory.folder("Views", in: sources),
            FileNodeFactory.file("NoteStore.swift", in: sources),
            FileNodeFactory.file("QuillnoteApp.swift", in: sources),
            FileNodeFactory.file("SearchIndex.swift", in: sources),
        ], of: sources)
    }

    /// The rail: Quillnote (active, three changes) and four invented neighbours in ordinary states.
    private static func makeRail() -> ProjectRailViewModel {
        let source = FakeProjectRailSource([root] + neighbours)
        source.snapshots = [
            root: ProjectRailSnapshot(branch: branch, changedFileCount: 3),
            neighbours[0]: ProjectRailSnapshot(branch: "main", changedFileCount: 2),
            neighbours[1]: ProjectRailSnapshot(branch: "main", changedFileCount: 0),
            neighbours[2]: ProjectRailSnapshot(branch: "release/1.2", changedFileCount: 0),
            neighbours[3]: ProjectRailSnapshot(branch: "main", changedFileCount: 1),
        ]
        source.activities = [
            root: [.idle],
            neighbours[0]: [.running(processNames: ["node"])],
        ]
        let sleeper = FakeSleeper()
        return ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "WebsiteSnapshotWindow"),
            sleep: { try await sleeper.sleep($0) }
        )
    }
}
