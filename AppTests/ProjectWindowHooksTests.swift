import CoreKit
import Foundation
@testable import Kite
import Testing

/// A window's hooks over several projects (brief 42c, decisions 6 and 9): the bell's "in view" is the active project
/// of a window on screen, the close questions cover every project, and only the active project matches the window.
@MainActor
struct ProjectWindowHooksTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow

    /// Harbor (first session) in the background, meadow (second session) active.
    private func twoProjects(
        _ sessions: [FakeTerminalSession]
    ) async throws -> (ProjectWindowsFixture, ProjectWindowID, WorkspaceViewModel, WorkspaceViewModel) {
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let id = fixture.window([harbor, meadow])
        let background = try #require(fixture.workspace(harbor))
        let active = try #require(fixture.workspace(meadow))
        // Reduce Motion changes how a bell shows; the machine's setting must not decide these tests (CLAUDE.md §8).
        for workspace in [background, active] {
            workspace.terminal.bellReduceMotion = { false }
        }
        await fixture.startTerminal(harbor)
        await fixture.startTerminal(meadow)
        fixture.hooks(id).applyVisibility()
        return (fixture, id, background, active)
    }

    private func isMarked(_ workspace: WorkspaceViewModel) -> Bool {
        workspace.terminal.tabs.first?.bell.isMarked ?? false
    }

    /// The badges of `url`'s rail tile, as the rail builds them from the registry's snapshot.
    private func railBadges(_ fixture: ProjectWindowsFixture, _ url: URL) -> [ProjectRailBadge.Kind] {
        guard let snapshot = fixture.workspaces.railSnapshot(for: url) else {
            return []
        }
        let item = ProjectRailItem(
            url: url,
            snapshot: snapshot,
            terminal: ProjectTerminalStatus(isTerminalRunning: false, claude: .none)
        )
        return ProjectRailBadge.badges(for: item).map(\.kind)
    }

    @Test func aBellInTheBackgroundProjectMarksItsTabAndItsRailTile() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, _, background, _) = try await twoProjects(sessions)
        sessions[0].onBell?()
        #expect(isMarked(background))
        #expect(fixture.workspaces.railSnapshot(for: harbor)?.hasBellMark == true)
        #expect(railBadges(fixture, harbor).contains(.bell))
        #expect(!railBadges(fixture, meadow).contains(.bell))
        fixture.close()
    }

    @Test func switchingToTheProjectClearsTheMarks() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id, background, _) = try await twoProjects(sessions)
        sessions[0].onBell?()
        fixture.windows.activate(harbor, in: id)
        fixture.hooks(id).applyVisibility()
        #expect(!isMarked(background))
        #expect(fixture.workspaces.railSnapshot(for: harbor)?.hasBellMark == false)
        #expect(!railBadges(fixture, harbor).contains(.bell))
        fixture.close()
    }

    /// The other project, now inactive in the same on-screen window, is in the background: its bell marks it.
    @Test func aBellInTheProjectSwitchedAwayFromMarksIt() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id, _, active) = try await twoProjects(sessions)
        fixture.windows.activate(harbor, in: id)
        fixture.hooks(id).applyVisibility()
        sessions[1].onBell?()
        #expect(isMarked(active))
        #expect(railBadges(fixture, meadow).contains(.bell))
        fixture.close()
    }

    @Test func aBellInTheShownProjectLeavesNoMark() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, _, _, active) = try await twoProjects(sessions)
        sessions[1].onBell?()
        #expect(!isMarked(active))
        #expect(fixture.workspaces.railSnapshot(for: meadow)?.hasBellMark == false)
        fixture.close()
    }

    @Test func aWindowOffScreenHasNoProjectInView() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id, _, active) = try await twoProjects(sessions)
        let screen = ProjectWindowScreenState()
        fixture.hooks(id, screen: screen).occlusionChanged?(false)
        sessions[1].onBell?()
        #expect(isMarked(active))
        fixture.hooks(id, screen: screen).occlusionChanged?(true)
        #expect(!isMarked(active))
        fixture.close()
    }

    @Test func onlyTheActiveProjectMatchesTheWindow() async throws {
        let (fixture, id, background, active) = try await twoProjects([])
        let identity = ObjectIdentifier(NSObject())
        fixture.hooks(id).installWindowMatcher? { $0 == identity }
        #expect(active.hostsWindow?(identity) == true)
        #expect(background.hostsWindow?(identity) == false)
        fixture.windows.activate(harbor, in: id)
        #expect(background.hostsWindow?(identity) == true)
        #expect(active.hostsWindow?(identity) == false)
        fixture.close()
    }

    @Test func bringingABackgroundProjectForwardMakesItActive() async throws {
        let (fixture, id, background, _) = try await twoProjects([])
        var activations = 0
        fixture.hooks(id).installWindowActivator? { activations += 1 }
        background.bringWindowForward()
        #expect(fixture.windows.activeProject(in: id) == harbor)
        #expect(activations == 1)
        fixture.close()
    }

    /// Idle shells only: probed, nothing busy, so the window closes without a question.
    @Test func anIdleWindowWithSeveralProjectsClosesWithoutAQuestion() async throws {
        let (fixture, id, background, active) = try await twoProjects([])
        var closes = 0
        let shouldClose = try #require(fixture.hooks(id).shouldClose)
        _ = shouldClose { closes += 1 }
        #expect(await Poll.until { closes == 1 })
        #expect(background.terminal.terminationPrompter.prompt == nil)
        #expect(active.terminal.terminationPrompter.prompt == nil)
        fixture.close()
    }

    /// Without running terminals or unsaved changes the close needs no probe at all.
    @Test func aWindowWithoutTerminalsClosesAtOnce() throws {
        let fixture = ProjectWindowsFixture()
        let id = fixture.window([harbor, meadow])
        let shouldClose = try #require(fixture.hooks(id).shouldClose)
        #expect(shouldClose {})
        fixture.close()
    }

    /// One Terminate / Cancel question for the window, asked in the busy background project, which is shown first.
    @Test func closingTheWindowAsksAboutEveryProjectsRunningProcesses() async throws {
        let busy = FakeTerminalSession()
        busy.foregroundActivityResult = .running(processNames: ["make"])
        let (fixture, id, background, _) = try await twoProjects([busy, FakeTerminalSession()])
        var closes = 0
        let shouldClose = try #require(fixture.hooks(id).shouldClose)
        #expect(!shouldClose { closes += 1 })
        #expect(await Poll.until { background.terminal.terminationPrompter.prompt != nil })
        let prompt = background.terminal.terminationPrompter.prompt
        #expect(prompt?.scope == .window)
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(prompt?.title(bundle: english, locale: Locale(identifier: "en"))
            == "Do you want to terminate running processes in this window?")
        #expect(prompt?.entries.count == 1)
        #expect(fixture.windows.activeProject(in: id) == harbor, "the question shows in its project")
        background.terminal.terminationPrompter.answer(true)
        #expect(await Poll.until { closes == 1 })
        fixture.close()
    }
}
