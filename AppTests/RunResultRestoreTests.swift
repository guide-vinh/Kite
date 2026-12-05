import CoreKit
import Foundation
@testable import Kite
import Testing

/// STATEFIX: the Run segment's latest run and its Problems list come back after a relaunch
/// (`RunPanelViewModel+Remember`): the result only, nothing runs again; a run still going at the quit reads as ended
/// without a result, and the problems' paths are resolved again.
@MainActor
struct RunResultRestoreTests {
    private typealias Fixture = RunPanelFixture

    private func stored(_ fixture: Fixture) -> RunResultRecord? {
        RunResultRecord.record(for: Fixture.project, in: fixture.fixture.store.value(for: AppSettings.runResults))
    }

    /// A second workspace over the same settings, its terminal not started: the relaunch.
    private func relaunched(_ fixture: Fixture) async -> WorkspaceViewModel {
        let workspace = fixture.fixture.makeWorkspace(project: Fixture.project)
        await workspace.run.parseTask?.value
        return workspace
    }

    @Test func theFinishedRunAndItsProblemsComeBackWithoutRunningAgain() async throws {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        session.lastOutput = "a.c:1:1: warning: unused\nb.c:2:3: error: nope"
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 2))
        await fixture.run.parseTask?.value
        #expect(stored(fixture)?.problems?.count == 2)
        let sessionsBefore = fixture.fixture.sessionProvider.queued.count

        let second = await relaunched(fixture)
        let run = try #require(second.run.latestRun)
        #expect(run.task == Fixture.build)
        #expect(run.state == .failed(exitStatus: 2))
        #expect(run.problems?.errorCount == 1 && run.problems?.warningCount == 1)
        #expect(run.problems?.rows.first?.location.url == nil, "a.c is not in the project: unresolved, not opened")
        #expect(second.terminal.tabs.isEmpty && second.run.trackers.isEmpty, "nothing runs again")
        #expect(fixture.fixture.sessionProvider.queued.count == sessionsBefore)
    }

    @Test func aRunStillGoingAtTheQuitEndedWithoutAResult() async throws {
        let fixture = await Fixture()
        fixture.nextSession()
        fixture.run.run(Fixture.lint)
        #expect(stored(fixture)?.state == .running)
        let run = try #require(await relaunched(fixture).run.latestRun)
        #expect(run.task == Fixture.lint)
        #expect(run.state == .endedWithoutResult)
        #expect(run.problems == nil)
    }

    @Test func noRememberedRunShowsNothing() async {
        let fixture = await Fixture()
        #expect(await relaunched(fixture).run.latestRun == nil)
    }

    @Test func theProblemsAreCappedAndTheRestCounted() {
        let problems = (1 ... 5).map {
            BuildProblem(path: "f.c", line: $0, column: nil, severity: .error, message: "e")
        }
        var run = RunRecord(task: Fixture.build, tabID: UUID(), folder: Fixture.project)
        run.problems = RunProblemList(
            report: BuildProblemReport(problems: problems, omittedCount: 1),
            locations: problems.map { _ in .unresolved(.missing) }
        )
        let record = RunResultRecord(project: Fixture.project, run: run, limit: 3)
        #expect(record.problems?.count == 3)
        #expect(record.omittedCount == 3)
    }

    @Test func aRecordRoundTrips() throws {
        var run = RunRecord(task: Fixture.lint, tabID: UUID(), folder: Fixture.project)
        run.state = .failed(exitStatus: 1)
        let record = RunResultRecord(project: Fixture.project, run: run)
        let decoded = try JSONDecoder().decode(RunResultRecord.self, from: JSONEncoder().encode(record))
        #expect(decoded == record)
        #expect(decoded.task.id == Fixture.lint.id)
    }
}
