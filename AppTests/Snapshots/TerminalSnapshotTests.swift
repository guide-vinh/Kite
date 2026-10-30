import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`): the terminal panel states in the whole
/// window, light and dark — exited tab, fallback notice, terminal error, no tabs. Fakes only (blank terminals).
@MainActor
struct TerminalSnapshotTests {
    private var cleanStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: SnapshotProject.root)
    }

    private func capture(
        _ name: String,
        in directory: URL,
        makeProject: () -> SnapshotProject,
        prepare: (WorkspaceViewModel) async -> Void
    ) async throws {
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let project = makeProject()
            guard let workspace = await project.open() else {
                Issue.record("Project did not open")
                return
            }
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            await project.expandPackages(in: workspace)
            await workspace.select(SnapshotProject.selectedFile).value
            await prepare(workspace)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    @Test func exitedTabSelected() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-exited", in: directory) {
            SnapshotProject(gitResult: .success(cleanStatus), sessions: SnapshotSessions.threeTabs())
        } prepare: { workspace in
            let terminal = workspace.terminal
            await SnapshotSessions.openTabs(3, in: terminal)
            let exited = terminal.tabs[2]
            (exited.session as? FakeTerminalSession)?.simulateExit(.exited(1))
            terminal.select(id: exited.id)
            #expect(exited.hasExited)
        }
    }

    @Test func fallbackNotice() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let environment = ShellEnvironment(
            shell: URL(filePath: "/fake/shell"), variables: [:], source: .fallback(.markerMissing)
        )
        try await capture("terminal-fallback", in: directory) {
            SnapshotProject(gitResult: .success(cleanStatus), environment: environment)
        } prepare: { workspace in
            #expect(await Poll.until { workspace.terminal.showsFallbackNotice && !workspace.terminal.tabs.isEmpty })
        }
    }

    @Test func terminalError() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-error", in: directory) {
            // A view that is not an NSView: "The terminal view could not be displayed."
            SnapshotProject(gitResult: .success(cleanStatus), sessions: [FakeTerminalSession(view: NSObject())])
        } prepare: { workspace in
            #expect(await Poll.until { workspace.terminal.tabs.first?.errorMessage != nil })
        }
    }

    @Test func noTabs() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-empty", in: directory) {
            SnapshotProject(gitResult: .success(cleanStatus))
        } prepare: { workspace in
            workspace.sidebarTab = .changes
            let terminal = workspace.terminal
            _ = await Poll.until { !terminal.tabs.isEmpty }
            terminal.closeSelectedTab()
            #expect(terminal.tabs.isEmpty)
        }
    }
}
