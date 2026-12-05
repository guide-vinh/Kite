import CoreKit
import Foundation
@testable import Kite
import Testing

/// Running a task (step 47, FR-RUN-06): the tab, its startup command and name, the end of the run, Run Again, a tab
/// closed mid-run, several runs. Fakes only: no shell starts.
@MainActor
struct RunPanelRunTests {
    private typealias Fixture = RunPanelFixture

    @Test func runOpensANamedTabThatTypesTheLineInTheTasksFolder() async {
        let fixture = await Fixture()
        await fixture.detect()
        let tabs = fixture.workspace.terminal.tabs.count
        let focusRequests = fixture.workspace.toolWindows.focusRequest(for: .terminal)
        fixture.workspace.toolWindows.hide(.terminal)
        fixture.run.run(Fixture.build)
        let configuration = fixture.fixture.sessionProvider.configurations.last
        #expect(fixture.workspace.terminal.tabs.count == tabs + 1)
        #expect(configuration?.startupCommand == "make build")
        #expect(configuration?.workingDirectory.standardizedFileURL == Fixture.project.standardizedFileURL)
        #expect(fixture.workspace.terminal.selectedTab?.displayTitle == "build")
        #expect(fixture.workspace.toolWindows.isVisible(.terminal), "the terminal panel is shown")
        #expect(
            fixture.workspace.toolWindows.focusRequest(for: .terminal) == focusRequests + 1,
            "the run's tab takes the keyboard (the Run button does not keep it)"
        )
        #expect(fixture.run.latestRun?.state == .running)
        #expect(fixture.run.latestRun?.task == Fixture.build)
    }

    /// AUDIT3 RN6: while the run runs, Stop presses Control-C in its tab; once it ended there is nothing to stop.
    @Test func stopInterruptsTheRunningTaskInItsTab() async {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        #expect(!fixture.run.canStop, "no run yet")
        fixture.run.run(Fixture.build)
        #expect(fixture.run.canStop)
        fixture.run.stop()
        #expect(session.pressedKeys == [.interrupt])
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 130))
        #expect(fixture.run.latestRun?.state == .failed(exitStatus: 130))
        #expect(!fixture.run.canStop, "an ended run offers Run Again")
        fixture.run.stop()
        #expect(session.pressedKeys == [.interrupt], "Stop does nothing after the end")
    }

    @Test func aNestedPackagesTaskRunsInItsFolder() async {
        let nested = ProjectTask(
            kind: .swiftPackage, name: "build (Packages/Core)", commandLine: "swift build", folder: "Packages/Core"
        )
        let fixture = await Fixture(tasks: [nested])
        fixture.run.run(nested)
        let folder = fixture.fixture.sessionProvider.configurations.last?.workingDirectory
        let expected = Fixture.project.appending(path: "Packages/Core", directoryHint: .isDirectory)
        #expect(folder?.standardizedFileURL == expected.standardizedFileURL)
    }

    @Test func historyIsStillRecordedAndTheMatchingCommandEndsTheRun() async {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        session.lastOutput = "Sources/Main.swift:3:7: error: cannot find 'x' in scope"
        session.simulateShellCommand(Fixture.command("ls", exitStatus: 0))
        #expect(fixture.run.latestRun?.state == .running, "another command does not end the run")
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 2))
        #expect(fixture.run.latestRun?.state == .failed(exitStatus: 2))
        await fixture.run.parseTask?.value
        #expect(fixture.run.latestRun?.problems?.rows.map(\.problem.message) == ["cannot find 'x' in scope"])
        let history = fixture.fixture.commandHistory
        let recordedBoth = await waitUntil {
            let recorded = await history.recorded
            let texts = recorded.map(\.text)
            return texts.contains("ls") && texts.contains("make build")
        }
        #expect(recordedBoth, "the history recorder still runs")
    }

    @Test func exitZeroSucceedsAndTheNextRunReplacesTheProblems() async {
        let fixture = await Fixture()
        let first = fixture.nextSession()
        fixture.run.run(Fixture.build)
        first.lastOutput = "a.c:1:1: warning: unused"
        first.simulateShellCommand(Fixture.command("make build", exitStatus: 0))
        #expect(fixture.run.latestRun?.state == .succeeded)
        await fixture.run.parseTask?.value
        #expect(fixture.run.latestRun?.problems?.warningCount == 1)
        let second = fixture.nextSession()
        fixture.run.run(Fixture.lint)
        #expect(fixture.run.latestRun?.problems == nil, "a new run clears the list")
        first.lastOutput = "b.c:2:2: error: late"
        second.lastOutput = "c.c:3:3: error: lint failed"
        first.simulateShellCommand(Fixture.command("make build", exitStatus: 1))
        #expect(fixture.run.latestRun?.task == Fixture.lint, "the list follows the latest started run")
        second.simulateShellCommand(Fixture.command("pnpm run lint", exitStatus: 1))
        await fixture.run.parseTask?.value
        #expect(fixture.run.latestRun?.problems?.rows.map(\.problem.path) == ["c.c"])
    }

    @Test func runAgainTypesTheLineInTheIdleRunTab() async {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 0))
        let tabs = fixture.workspace.terminal.tabs.count
        session.foregroundActivityResult = .idle
        await fixture.run.runAgain()
        #expect(session.typedLines == ["make build"])
        #expect(fixture.workspace.terminal.tabs.count == tabs, "no new tab")
        #expect(fixture.run.latestRun?.state == .running)
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 3))
        #expect(fixture.run.latestRun?.state == .failed(exitStatus: 3))
    }

    /// TERMTAB: a run tab moved to the editor area is typed into there and takes the keyboard there; the panel stays.
    @Test func runAgainInATopStripRunTabFocusesItInTheEditorArea() async throws {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        let tab = try #require(fixture.workspace.terminal.selectedTab)
        await fixture.workspace.moveTerminalToEditorArea(tab.id)?.value
        session.simulateShellCommand(Fixture.command("make build", exitStatus: 0))
        session.foregroundActivityResult = .idle
        let panelFocus = fixture.workspace.toolWindows.focusRequest(for: .terminal)
        let topFocus = fixture.workspace.editorTabs.terminalFocusRequest.count
        await fixture.run.runAgain()
        #expect(session.typedLines == ["make build"])
        #expect(fixture.workspace.toolWindows.focusRequest(for: .terminal) == panelFocus, "the panel does not take it")
        #expect(await Poll.until { fixture.workspace.editorTabs.terminalFocusRequest.count > topFocus })
        #expect(fixture.workspace.editorTabs.activeTab?.terminal === tab)
    }

    @Test func runAgainOpensANewTabWhileTheRunTabIsBusy() async {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        session.foregroundActivityResult = .running(processNames: ["make"])
        let tabs = fixture.workspace.terminal.tabs.count
        await fixture.run.runAgain()
        #expect(session.typedLines.isEmpty)
        #expect(fixture.workspace.terminal.tabs.count == tabs + 1)
        #expect(fixture.fixture.sessionProvider.configurations.last?.startupCommand == "make build")
    }

    @Test func aTabClosedMidRunEndsItWithoutResult() async throws {
        let fixture = await Fixture()
        fixture.nextSession()
        fixture.run.run(Fixture.build)
        let tabID = try #require(fixture.run.latestRun?.tabID)
        fixture.workspace.terminal.closeTab(id: tabID)
        #expect(await waitUntil { fixture.run.latestRun?.state == .endedWithoutResult })
        #expect(fixture.run.trackers.isEmpty)
    }

    @Test func aShellThatEndedMidRunEndsItWithoutResult() async {
        let fixture = await Fixture()
        let session = fixture.nextSession()
        fixture.run.run(Fixture.build)
        session.simulateExit(.exited(1))
        #expect(fixture.run.latestRun?.state == .endedWithoutResult)
        #expect(fixture.run.latestRun?.problems == nil)
    }
}
