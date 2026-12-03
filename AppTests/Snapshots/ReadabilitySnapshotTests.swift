import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `f-*.png`): workspace (sidebar at its 260 pt default, nested
/// folders with indent guides, real file icons, a long tree name, a long Get Info name),
/// Changes, Welcome, and the terminal with REAL SwiftTerm views fed sample ANSI output (single tab and three tabs),
/// light and dark.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ReadabilitySnapshotTests {
    private let root = SnapshotProject.root
    private static let terminalPanelSize = NSSize(width: 900, height: 360)

    /// The terminal background for `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        let named = NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()
        var color = KiteTheme.nsColor(.terminalBackground).cgColor
        named.performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground).cgColor
        }
        return color
    }

    private var sampleStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: root)
    }

    private func capture(
        _ name: String,
        in directory: URL,
        status: GitRepositoryStatus,
        tabTitles: [String],
        prepare: (SnapshotProject, WorkspaceViewModel) async -> Void
    ) async throws {
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let project = SnapshotProject(gitResult: .success(status), sessions: output.sessions(titles: tabTitles))
            guard let workspace = await project.open() else {
                Issue.record("Project did not open")
                return
            }
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(tabTitles.count, in: workspace.terminal)
            await prepare(project, workspace)
            try await Task.sleep(for: SnapshotRenderer.settleTime) // Let the terminal views take their size.
            output.feedSample(matching: status) // The window's status (brief 43 Peer 6 item 2).
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                backdrop: Self.backdrop(appearance)
            )
            await project.close()
            window.close()
        }
    }

    @Test func workspaceWithLongNamesAndTerminalOutput() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture(
            "f-workspace-files", in: directory, status: sampleStatus, tabTitles: ["zsh — Kite", "zsh — Packages", "zsh"]
        ) { project, workspace in
            await project.expandPackages(in: workspace, nested: true)
            await workspace.select(SnapshotProject.longFile).value
            #expect(await Poll.until { workspace.branchLine != nil })
        }
    }

    @Test func changesWithSingleTab() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture(
            "f-workspace-changes", in: directory, status: SnapshotChanges.status(root: root), tabTitles: ["zsh — Kite"]
        ) { _, workspace in
            workspace.sidebarTab = .changes
            #expect(await Poll
                .until { workspace.git.state != .waitingForEnvironment && workspace.git.state != .loading })
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminalPanelSingleAndMultiTab() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let variants = [("f-terminal-single", ["zsh — Kite"]), ("f-terminal", ["zsh — Kite", "zsh", "make"])]
        for (name, titles) in variants {
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let output = SampleTerminalOutput()
                let fixture = TerminalTestFixture()
                fixture.sessionProvider.queued = output.sessions(titles: titles)
                await fixture.loader.load()
                let terminal = fixture.makeViewModel()
                let panel = TerminalPanelView(viewModel: terminal)
                let window = SnapshotRenderer.window(with: panel, appearance: appearance, size: Self.terminalPanelSize)
                await SnapshotSessions.openTabs(titles.count, in: terminal)
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                output.feedSample()
                try await SnapshotRenderer.render(
                    window, name: name, appearance: appearanceName, in: directory,
                    backdrop: Self.backdrop(appearance)
                )
                terminal.terminateAll()
                window.close()
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func welcome() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let recents = ["Kite", "SwiftTerm", "dotfiles", "Prototype"].map {
            URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
        }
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
            let window = SnapshotRenderer.window(with: RootView(viewModel: picker), appearance: appearance)
            try await SnapshotRenderer.render(window, name: "f-welcome", appearance: name, in: directory)
            window.close()
        }
    }
}
