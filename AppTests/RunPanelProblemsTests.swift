import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Problems list (step 47, FR-RUN-07/08): without shell integration Read Output parses the tab's scrollback; a
/// resolved row opens its file at its line and column through the workspace's `open(url:line:column:)`; an unresolved
/// row opens nothing; Return on a task row runs it.
@MainActor
final class RunPanelProblemsTests {
    private let project: URL

    init() throws {
        project = FileManager.default.temporaryDirectory
            .appending(path: "kite-run-problems-" + UUID().uuidString, directoryHint: .isDirectory)
        let sources = project.appending(path: "Sources", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: sources, withIntermediateDirectories: true)
        try Data("let a = 1\nlet b = x\n".utf8).write(to: sources.appending(path: "Main.swift"))
    }

    deinit {
        // Best-effort cleanup of the test's own temporary folder; a leftover there harms nothing.
        try? FileManager.default.removeItem(at: project)
    }

    private static let output = """
    Compiling Maple
    Sources/Main.swift:2:9: error: cannot find 'x' in scope
    Sources/Gone.swift:4:1: warning: unused variable 'y'
    """

    @Test func withoutShellIntegrationReadOutputParsesTheScrollback() async {
        let fixture = await RunPanelFixture(project: project)
        let session = fixture.nextSession(status: .off)
        fixture.run.run(RunPanelFixture.build)
        #expect(fixture.run.latestRun?.needsShellIntegration == true)
        #expect(fixture.run.latestRun?.problems == nil)
        session.scrollbackTextResult = Self.output
        await fixture.run.readOutput()
        let request = session.scrollbackTextRequests.last
        #expect(request?.maxLines == Limits.problemScanLines)
        #expect(request?.maxBytes == Limits.problemScanBytes)
        #expect(fixture.run.latestRun?.state == .readFromOutput)
        #expect(fixture.run.latestRun?.problems?.errorCount == 1)
        #expect(fixture.run.latestRun?.problems?.warningCount == 1)
    }

    @Test func aShellStillWaitingAfterTheGraceNeedsIntegration() async {
        let fixture = await RunPanelFixture()
        let run = RunPanelViewModel(
            projectRoot: RunPanelFixture.project, services: fixture.fixture.services.run,
            terminal: fixture.workspace.terminal, logger: WorkspaceFixture.logger, integrationGrace: .milliseconds(20)
        )
        fixture.nextSession(status: .waiting)
        run.run(RunPanelFixture.build)
        #expect(run.latestRun?.needsShellIntegration == false)
        #expect(await waitUntil { run.latestRun?.needsShellIntegration == true })
    }

    @Test func aShellThatBecameActiveNeedsNoReadOutput() async {
        let fixture = await RunPanelFixture()
        let session = fixture.nextSession(status: .waiting)
        fixture.run.run(RunPanelFixture.build)
        session.simulateShellIntegrationStatus(.off)
        #expect(fixture.run.latestRun?.needsShellIntegration == true)
        session.simulateShellIntegrationStatus(.active)
        #expect(fixture.run.latestRun?.needsShellIntegration == false)
    }

    @Test func aResolvedRowOpensItsFileAtItsLineAndColumn() async throws {
        let fixture = await RunPanelFixture(project: project)
        let session = fixture.nextSession()
        fixture.run.run(RunPanelFixture.build)
        session.lastOutput = Self.output
        session.simulateShellCommand(RunPanelFixture.command("make build", exitStatus: 1))
        await fixture.run.parseTask?.value
        let rows = try #require(fixture.run.latestRun?.problems?.rows)
        #expect(rows.map(\.isOpenable) == [true, false])
        #expect(rows[0].position == "2:9")
        #expect(rows[0].helpPath == "Sources/Main.swift")
        #expect(rows[1].location == .unresolved(.missing))
        let opened = CallRecorder<String>()
        fixture.run.openLocation = { url, line, column in
            opened.record("\(url.lastPathComponent) \(line) \(column)")
        }
        fixture.run.activate(.problem(rows[0].id))
        fixture.run.open(rows[1])
        #expect(opened.values == ["Main.swift 2 9"], "the unresolved row opens nothing")
    }

    @Test func aRowClickReachesTheWorkspacesOpenRoute() async throws {
        let fixture = await RunPanelFixture(project: project)
        let session = fixture.nextSession()
        fixture.run.run(RunPanelFixture.build)
        session.lastOutput = Self.output
        session.simulateShellCommand(RunPanelFixture.command("make build", exitStatus: 1))
        await fixture.run.parseTask?.value
        let row = try #require(fixture.run.latestRun?.problems?.rows.first)
        fixture.run.open(row)
        let file = project.appending(path: "Sources/Main.swift", directoryHint: .notDirectory)
        #expect(fixture.workspace.selection?.standardizedFileURL == file.standardizedFileURL)
    }

    @Test func returnOnATaskRowRunsIt() async {
        let fixture = await RunPanelFixture()
        await fixture.detect()
        fixture.run.activate(.task(RunPanelFixture.lint.id))
        #expect(fixture.fixture.sessionProvider.configurations.last?.startupCommand == "pnpm run lint")
        #expect(fixture.run.latestRun?.task == RunPanelFixture.lint)
    }
}
