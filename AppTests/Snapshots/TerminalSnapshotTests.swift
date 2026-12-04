import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`): the terminal panel states in the whole
/// window, light and dark — exited tab, fallback notice, terminal error, no tabs. Fakes only; the exited tab shows
/// sample output in a real (never started) Kite terminal view, `project.yml` its YAML in the editor.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalSnapshotTests {
    private var cleanStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: SnapshotProject.root)
    }

    private func capture(
        _ name: String,
        in directory: URL,
        sample: String? = nil,
        makeProject: (SampleTerminalOutput) -> SnapshotProject,
        prepare: (WorkspaceViewModel) async -> Void
    ) async throws {
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let project = makeProject(output)
            project.showsProjectYAML()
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
            if let sample {
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                output.feedSample(sample)
            }
            try await SnapshotRenderer.render(
                window, name: name, appearance: appearanceName, in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            workspace.terminal.terminateAll()
            await project.close()
            window.close()
        }
    }

    @Test func exitedTabSelected() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-exited", in: directory, sample: SampleTerminalOutput.exitedSample) { output in
            SnapshotProject(
                gitResult: .success(cleanStatus), sessions: output.sessions(titles: SnapshotSessions.threeTabTitles)
            )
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
            shell: URL(filePath: "/fake/bin/zsh"), variables: [:], source: .fallback(.markerMissing)
        )
        try await capture("terminal-fallback", in: directory) { _ in
            SnapshotProject(gitResult: .success(cleanStatus), environment: environment)
        } prepare: { workspace in
            #expect(await Poll.until { workspace.terminal.showsFallbackNotice && !workspace.terminal.tabs.isEmpty })
        }
    }

    @Test func terminalError() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-error", in: directory) { _ in
            // A view that is not an NSView: "The terminal view could not be displayed."
            SnapshotProject(gitResult: .success(cleanStatus), sessions: [FakeTerminalSession(view: NSObject())])
        } prepare: { workspace in
            #expect(await Poll.until { workspace.terminal.tabs.first?.error != nil })
        }
    }

    @Test func noTabs() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("terminal-empty", in: directory) { _ in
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
