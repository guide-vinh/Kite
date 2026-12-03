import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, see `SnapshotRenderer`): the workspace window, title bar included,
/// in light and dark — Files with a selected file, Changes, not a repository, loading, error banner. Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WorkspaceWindowSnapshotTests {
    private let root = SnapshotProject.root

    private var sampleStatus: GitRepositoryStatus {
        GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: root)
    }

    /// Opens `project` in a window per appearance, runs `prepare`, renders `name`.
    private func capture(
        _ name: String,
        in directory: URL,
        makeProject: () -> SnapshotProject,
        prepare: (SnapshotProject, WorkspaceViewModel) async -> Void
    ) async throws {
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let project = makeProject()
            guard let workspace = await project.open() else {
                Issue.record("Project did not open")
                return
            }
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace),
                appearance: appearance
            )
            await prepare(project, workspace)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    @Test func workspaceWithSelectedFile() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("workspace", in: directory) {
            SnapshotProject(gitResult: .success(sampleStatus), sessions: SnapshotSessions.threeTabs())
        } prepare: { project, workspace in
            await project.expandPackages(in: workspace)
            await workspace.select(SnapshotProject.selectedFile).value
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            #expect(await Poll.until { workspace.branchLine != nil })
        }
    }

    @Test func changesWithMergeAndEveryBadge() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let status = SnapshotChanges.status(root: root)
        try await capture("changes", in: directory) {
            SnapshotProject(gitResult: .success(status), sessions: SnapshotSessions.threeTabs())
        } prepare: { _, workspace in
            workspace.sidebarTab = .changes
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            #expect(await Poll
                .until { workspace.git.state != .waitingForEnvironment && workspace.git.state != .loading })
        }
        try await SnapshotChanges.renderSelectedRow(status: status, in: directory)
    }

    @Test func notARepository() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("non-repo", in: directory) {
            SnapshotProject(gitResult: .failure(.notARepository), sessions: SnapshotSessions.threeTabs())
        } prepare: { _, workspace in
            workspace.sidebarTab = .changes
            await workspace.select(SnapshotProject.selectedFile).value
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            #expect(await Poll.until { workspace.git.state == .notARepository })
        }
    }

    @Test func loading() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("loading", in: directory) {
            SnapshotProject(gitResult: .success(sampleStatus), holdsEnvironment: true)
        } prepare: { _, workspace in
            workspace.sidebarTab = .changes
            #expect(workspace.terminal.isLoading)
        }
    }

    @Test func errorBanner() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        try await capture("error-banner", in: directory) {
            SnapshotProject(gitResult: .failure(.commandFailed(exitCode: 128)), sessions: SnapshotSessions.threeTabs())
        } prepare: { _, workspace in
            workspace.sidebarTab = .changes
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            #expect(await Poll.until { workspace.errorMessage != nil })
        }
    }
}
