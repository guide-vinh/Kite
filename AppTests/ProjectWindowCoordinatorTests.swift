import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The rail's switching and Close Project once a window holds several projects (brief 42c, decisions 2 and 6).
@MainActor
struct ProjectWindowCoordinatorTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    @Test func switchingInsideAWindowMakesTheProjectActiveThere() {
        let fixture = ProjectWindowsFixture()
        let id = fixture.window([harbor, meadow])
        fixture.coordinator.bringForward(harbor, matchingFrameOf: meadow)
        #expect(fixture.windows.activeProject(in: id) == harbor)
        #expect(fixture.appKit.switches == [.init(target: harbor, source: meadow)])
        fixture.close()
    }

    @Test func switchingToAnotherWindowsProjectActivatesItThereAndBringsThatWindowForward() {
        let fixture = ProjectWindowsFixture()
        let other = fixture.window([lantern, meadow])
        let current = fixture.window([harbor])
        fixture.coordinator.bringForward(lantern, matchingFrameOf: harbor)
        #expect(fixture.windows.activeProject(in: other) == lantern)
        #expect(fixture.windows.activeProject(in: current) == harbor)
        #expect(fixture.appKit.switches == [.init(target: lantern, source: harbor)])
        fixture.close()
    }

    @Test func closingAWindowsOnlyProjectClosesTheWindowThroughItsGuard() {
        let fixture = ProjectWindowsFixture()
        _ = fixture.window([harbor])
        fixture.coordinator.requestClose(harbor)
        #expect(fixture.appKit.closeRequests == [harbor])
        #expect(fixture.workspace(harbor) != nil, "the window's own close ends it")
        fixture.close()
    }

    @Test func closingOneOfSeveralProjectsClosesOnlyThatProject() async {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let id = fixture.window([harbor, meadow])
        await fixture.startTerminal(harbor)
        await fixture.startTerminal(meadow)
        let closed = OSAllocatedUnfairLock<[URL]>(initialState: [])
        fixture.coordinator.didCloseProject = { url in closed.withLock { $0.append(url) } }
        fixture.coordinator.requestClose(meadow)
        #expect(await Poll.until { fixture.workspace(meadow) == nil })
        #expect(closed.withLock { $0 } == [meadow])
        #expect(fixture.windows.projects(in: id) == [harbor])
        #expect(fixture.windows.activeProject(in: id) == harbor, "the window shows the next project")
        #expect(sessions[1].terminateCount == 1, "its terminal sessions ended")
        #expect(sessions[0].terminateCount == 0, "the other project's did not")
        #expect(fixture.appKit.closeRequests.isEmpty, "the window stays")
        fixture.close()
    }

    /// The project's own Terminate / Cancel question, asked while it is the shown project, in project wording (the
    /// window stays); Cancel keeps it.
    @Test func closingABusyProjectAsksInItAndCancelKeepsIt() async throws {
        let busy = FakeTerminalSession()
        busy.foregroundActivityResult = .running(processNames: ["make"])
        let fixture = ProjectWindowsFixture(sessions: [busy])
        let id = fixture.window([harbor, meadow])
        let workspace = try #require(fixture.workspace(harbor))
        await fixture.startTerminal(harbor)
        fixture.coordinator.requestClose(harbor)
        #expect(fixture.windows.activeProject(in: id) == harbor, "the question shows in its own view")
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        let prompt = try #require(workspace.terminal.terminationPrompter.prompt)
        #expect(prompt.scope == .project)
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(prompt.title(bundle: english, locale: Locale(identifier: "en"))
            == "Do you want to terminate running processes in this project?")
        workspace.terminal.terminationPrompter.answer(false)
        try await Task.sleep(for: .milliseconds(50))
        #expect(fixture.windows.projects(in: id) == [harbor, meadow])
        #expect(busy.terminateCount == 0)
        fixture.coordinator.requestClose(harbor)
        #expect(await Poll.until { workspace.terminal.terminationPrompter.prompt != nil })
        workspace.terminal.terminationPrompter.answer(true)
        #expect(await Poll.until { fixture.windows.projects(in: id) == [meadow] })
        fixture.close()
    }
}
