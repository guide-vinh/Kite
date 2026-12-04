import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in Kite Sky evidence (`KITE_SNAPSHOT_DIR`, files `<renderPrefix>-*.png`), light and dark, laid out like the
/// round-4 B
/// renders: Workspace Files (project.yml selected), Workspace Changes (merge, every section, ↑↓), Welcome (one missing
/// folder) and the terminal panel. Terminals are REAL Kite terminal views fed `ClaudeCodeSampleOutput`. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct KiteSkySnapshotTests {
    private let root = SnapshotProject.root
    /// File name prefix of this render round (`h-workspace-files-light.png`, …).
    private static let renderPrefix = "h"
    private static let tabTitles = ["claude — Kite", "zsh — Packages"]
    private static let terminalPanelSize = NSSize(width: Layout.windowDefaultWidth, height: 420)

    private var sampleStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: root)
    }

    /// The terminal background for `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground).cgColor
        }
        return color
    }

    private func captureWorkspace(
        _ name: String,
        in directory: URL,
        status: GitRepositoryStatus,
        prepare: (SnapshotProject, WorkspaceViewModel) async -> Void
    ) async throws {
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let sessions = output.sessions(titles: Self.tabTitles)
            let project = SnapshotProject(gitResult: .success(status), sessions: sessions)
            guard let workspace = await project.open() else {
                Issue.record("Project did not open")
                return
            }
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(Self.tabTitles.count, in: workspace.terminal)
            await prepare(project, workspace)
            try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the terminal views take their size.
            output.feedSample(ClaudeCodeSampleOutput.sessionText)
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory, backdrop: Self.backdrop(appearance),
                // Drawn from their own captures: the window's pass drew them upside down (RV-REL).
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            await project.close()
            window.close()
        }
    }

    @Test func workspaceFiles() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await captureWorkspace(
            "\(Self.renderPrefix)-workspace-files",
            in: directory,
            status: sampleStatus
        ) { project, workspace in
            await project.expandPackages(in: workspace, nested: true)
            await workspace.select(SnapshotProject.selectedFile).value
            #expect(await Poll.until { workspace.branchLine != nil })
        }
    }

    @Test func workspaceChanges() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let status = SnapshotChanges.status(root: root)
        try await captureWorkspace(
            "\(Self.renderPrefix)-workspace-changes",
            in: directory,
            status: status
        ) { _, workspace in
            workspace.sidebarTab = .changes
            await workspace.select(SnapshotProject.selectedFile).value
            #expect(await Poll.until { workspace.branchLine != nil })
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminalPanel() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let fixture = TerminalTestFixture()
            fixture.sessionProvider.queued = output.sessions(titles: Self.tabTitles)
            await fixture.loader.load()
            let terminal = fixture.makeViewModel()
            let panel = TerminalPanelView(viewModel: terminal)
            let window = SnapshotRenderer.window(with: panel, appearance: appearance, size: Self.terminalPanelSize)
            await SnapshotSessions.openTabs(Self.tabTitles.count, in: terminal)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(ClaudeCodeSampleOutput.text)
            try await SnapshotRenderer.render(
                window, name: "\(Self.renderPrefix)-terminal", appearance: appearanceName, in: directory,
                backdrop: Self.backdrop(appearance)
            )
            terminal.terminateAll()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func welcome() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let recents = ["Developer/Kite", "Developer/pen-studio", "Documents/Dự án Website", "Developer/old-prototype"]
            .map { FileManager.default.homeDirectoryForCurrentUser.appending(path: $0, directoryHint: .isDirectory) }
        for (name, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let fixture = WorkspaceFixture()
            fixture.store.set(recents, for: AppSettings.recentProjects)
            let picker = ProjectPickerViewModel(
                store: fixture.store,
                picker: FakeFolderPicker(),
                validator: FakeFolderValidator(directories: Set(recents.dropLast())),
                appName: "Kite",
                logger: WorkspaceFixture.logger,
                restoresOpenProjects: false
            )
            await picker.refreshAvailability()
            let window = SnapshotRenderer.window(
                with: RootView(viewModel: picker),
                appearance: appearance,
                size: NSSize(width: Layout.welcomeWindowWidth.base, height: Layout.welcomeWindowHeight.base)
            )
            try await SnapshotRenderer.render(
                window,
                name: "\(Self.renderPrefix)-welcome",
                appearance: name,
                in: directory
            )
            window.close()
        }
    }
}
