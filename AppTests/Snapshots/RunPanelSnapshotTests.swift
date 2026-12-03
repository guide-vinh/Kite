import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Evidence and layout audit of the Run segment (step 47, FR-RUN-05…08), Medium and Extra Large, English and
/// Vietnamese, light and dark (reduced matrix: normal and worst): `s47-run-<state>-<size>-<en|vi>-<light|dark>.png`, a
/// project window with the sidebar on Run:
/// - `tasks`: Make targets (one with a description), package scripts, Swift package tasks (one nested);
/// - `empty`: no manifest gave a task; `failure`: a `package.json` that is not valid, beside the Makefile's tasks;
/// - `running`: a task's run in its terminal tab; `problems`: a failed run with errors, warnings, a long message and a
///   row whose file is not in the project (dimmed); `noIntegration`: a run without shell integration (Read Output).
/// Fakes only (no shell starts); the problems' files are real files in a temporary project named "maple".
@MainActor
@Suite(.tags(.rendering), .runsRendering)
final class RunPanelSnapshotTests {
    enum State: String, CaseIterable {
        case tasks, empty, failure, running, problems, noIntegration
    }

    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    nonisolated static let languages = ["en", "vi"]

    private static let tasks = [
        ProjectTask(kind: .make, name: "build", detail: "Build the app and its packages", commandLine: "make build"),
        ProjectTask(kind: .make, name: "test", commandLine: "make test"),
        ProjectTask(kind: .packageScript(.pnpm), name: "dev", commandLine: "pnpm run dev"),
        ProjectTask(kind: .packageScript(.pnpm), name: "lint", commandLine: "pnpm run lint"),
        ProjectTask(kind: .swiftPackage, name: "build", commandLine: "swift build"),
        ProjectTask(
            kind: .swiftPackage, name: "test (Packages/Core)", commandLine: "swift test --package-path Packages/Core"
        ),
    ]

    private static let output = """
    Building for debugging...
    Sources/Maple/Main.swift:12:9: error: cannot find 'session' in scope
    Sources/Maple/Main.swift:20:5: warning: initialization of immutable value 'count' was never used; \
    consider replacing with assignment to '_' or removing it
    Sources/Maple/Store.swift:41:13: error: value of type 'Store' has no member 'reload'
    Generated/Bridge.swift:3:1: warning: file was not found on disk any more
    """

    private let base: URL
    private let project: URL

    init() throws {
        base = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-snapshots-" + UUID().uuidString, directoryHint: .isDirectory)
        project = base.appending(path: "maple", directoryHint: .isDirectory)
        let sources = project.appending(path: "Sources/Maple", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        for name in ["Main.swift", "Store.swift"] {
            try Data("// \(name)\n".utf8).write(to: sources.appending(path: name, directoryHint: .notDirectory))
        }
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: base)
    }

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: RunPanelSnapshotTests.self)
            .pairs(RunPanelSnapshotTests.sizes, RunPanelSnapshotTests.languages)
    )
    func runSegment(size: UITextSize, language: String) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
            .with(size: size, in: Self.sizes, language: language, in: Self.languages)
        for state in State.allCases {
            for appearance in matrix.appearances() {
                try await render(state, size: size, language: language, appearance: appearance, in: directory)
            }
        }
    }

    /// POL1: the navigator and its rows at Small in Vietnamese (the narrowest text with the longer strings), which the
    /// reduced matrix above never draws: the tasks and the problems, light and dark.
    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func navigatorAtSmallInVietnamese() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for state in [State.tasks, .problems] {
            for appearance in SnapshotRenderer.appearances {
                try await render(state, size: .small, language: "vi", appearance: appearance, in: directory)
            }
        }
    }

    private func render(
        _ state: State, size: UITextSize, language: String, appearance: RenderMatrix.Appearance, in directory: URL
    ) async throws {
        let fixture = WorkspaceFixture()
        fixture.store.set(SidebarTab.run, for: AppSettings.sidebarToolWindow)
        let workspace = try await workspace(fixture, state: state)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace)
                .appTheme(TextSizeSnapshotTests.theme(size, store: fixture.store))
                .environment(\.locale, Locale(identifier: language)),
            appearance: appearance.appearance
        )
        try await SnapshotRenderer.render(
            window, name: "s47-run-\(state.rawValue)-\(size.rawValue)-\(language)",
            appearance: appearance.name, in: directory
        )
        window.close()
        workspace.close()
    }

    private func workspace(_ fixture: WorkspaceFixture, state: State) async throws -> WorkspaceViewModel {
        let failure = ProjectTaskSourceFailure(
            sourcePath: "package.json", error: .invalidPackageJSON(path: "package.json")
        )
        switch state {
        case .empty: await fixture.taskDetector.set(tasks: [])
        case .failure: await fixture.taskDetector.set(tasks: Array(Self.tasks.prefix(2)), failures: [failure])
        default: await fixture.taskDetector.set(tasks: Self.tasks)
        }
        let workspace = fixture.makeWorkspace(project: project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        workspace.run.viewAppeared()
        await workspace.run.detectionTask?.value
        try await startRun(in: workspace, fixture: fixture, state: state)
        return workspace
    }

    private func startRun(in workspace: WorkspaceViewModel, fixture: WorkspaceFixture, state: State) async throws {
        guard [State.running, .problems, .noIntegration].contains(state) else { return }
        let session = FakeTerminalSession()
        session.simulateShellIntegrationStatus(state == .noIntegration ? .off : .active)
        fixture.sessionProvider.queued.append(session)
        try workspace.run.run(#require(Self.tasks.first))
        guard state == .problems else { return }
        session.lastOutput = Self.output
        session.simulateShellCommand(ShellCommand(
            text: "make build", startedAt: .distantPast, finishedAt: .distantPast, exitStatus: 1
        ))
        await workspace.run.parseTask?.value
    }
}
