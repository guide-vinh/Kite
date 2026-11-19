import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// The maximized terminal header's bell button (step 42 verify finding 5): shown only while the window's terminal is
/// maximized and another project of the same window has a bell mark; its click makes that project active (the rail
/// tile's path); its label in English and Vietnamese.
@MainActor
struct TerminalBellJumpTests {
    private let harbor = ProjectWindowsFixture.harbor
    private let meadow = ProjectWindowsFixture.meadow
    private let lantern = ProjectWindowsFixture.lantern

    /// A window holding `urls` (the last one active), each with a started terminal over its own fake session.
    private func window(
        _ urls: [URL], sessions: [FakeTerminalSession]
    ) async -> (ProjectWindowsFixture, ProjectWindowID) {
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let id = fixture.window(urls)
        for url in urls {
            await fixture.startTerminal(url)
        }
        fixture.hooks(id).applyVisibility()
        return (fixture, id)
    }

    private func isMarked(_ fixture: ProjectWindowsFixture, _ url: URL) -> Bool {
        fixture.workspace(url)?.terminal.tabs.contains { $0.bell.isMarked } ?? false
    }

    private func maximize(_ fixture: ProjectWindowsFixture, _ url: URL) throws {
        let workspace = try #require(fixture.workspace(url))
        workspace.toggleTerminalMaximized()
        #expect(workspace.toolWindows.isTerminalMaximized)
    }

    // MARK: The rule

    @Test func targetIsTheFirstOtherMarkedProjectInRailOrderOnlyWhileMaximized() {
        let marked: Set<URL> = [meadow, lantern]
        let projects = [harbor, meadow, lantern]
        #expect(TerminalBellJump.target(
            isMaximized: true, active: harbor, windowProjects: projects, hasBellMark: marked.contains
        ) == meadow)
        #expect(TerminalBellJump.target(
            isMaximized: false, active: harbor, windowProjects: projects, hasBellMark: marked.contains
        ) == nil)
        #expect(TerminalBellJump.target(
            isMaximized: true, active: meadow, windowProjects: projects, hasBellMark: marked.contains
        ) == lantern, "the active project's own mark never counts")
        #expect(TerminalBellJump.target(
            isMaximized: true, active: harbor, windowProjects: projects, hasBellMark: { _ in false }
        ) == nil)
        #expect(TerminalBellJump.target(
            isMaximized: true, active: nil, windowProjects: projects, hasBellMark: marked.contains
        ) == nil)
    }

    /// MAX-rail: the maximized window keeps its rail, whose tile shows the bell; only a window without one shows the
    /// header's button.
    @Test func theHeaderShowsTheButtonOnlyWhileMaximizedWithoutARail() {
        let jump = TerminalBellJump(project: harbor, projectName: "harbor") {}
        #expect(TerminalBellJump.shown(jump, isMaximized: true, windowHasRail: false)?.project == harbor)
        #expect(TerminalBellJump.shown(jump, isMaximized: true, windowHasRail: true) == nil, "the rail shows the bell")
        #expect(TerminalBellJump.shown(jump, isMaximized: false, windowHasRail: false) == nil)
        #expect(TerminalBellJump.shown(jump, isMaximized: false, windowHasRail: true) == nil)
        #expect(TerminalBellJump.shown(nil, isMaximized: true, windowHasRail: false) == nil)
    }

    // MARK: A window's hooks

    @Test func shownOnlyWhileMaximizedWithAnotherProjectOfTheWindowMarked() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id) = await window([harbor, meadow], sessions: sessions)
        sessions[0].onBell?() // Harbor, in the background.
        #expect(isMarked(fixture, harbor))
        #expect(fixture.hooks(id).maximizedBell(rail: nil) == nil, "not maximized: the rail shows the bell")
        try maximize(fixture, meadow)
        let jump = try #require(fixture.hooks(id).maximizedBell(rail: nil))
        #expect(jump.project == harbor)
        #expect(jump.projectName == "harbor")
        fixture.workspace(meadow)?.toggleTerminalMaximized()
        #expect(fixture.hooks(id).maximizedBell(rail: nil) == nil, "restored: gone")
        fixture.close()
    }

    @Test func aBellInAnotherWindowsProjectShowsNothing() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let fixture = ProjectWindowsFixture(sessions: sessions)
        let other = fixture.window([harbor])
        let current = fixture.window([meadow])
        await fixture.startTerminal(harbor)
        await fixture.startTerminal(meadow)
        let screen = ProjectWindowScreenState()
        screen.isOnScreen = false // Harbor's window is behind: its bell marks it.
        fixture.hooks(other, screen: screen).applyVisibility()
        fixture.hooks(current).applyVisibility()
        sessions[0].onBell?()
        #expect(isMarked(fixture, harbor))
        try maximize(fixture, meadow)
        #expect(fixture.hooks(current).maximizedBell(rail: nil) == nil)
        fixture.close()
    }

    @Test func theActiveProjectsOwnMarksShowNothing() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id) = await window([harbor, meadow], sessions: sessions)
        let screen = ProjectWindowScreenState()
        fixture.hooks(id, screen: screen).occlusionChanged?(false) // Off screen: meadow's own bell marks its tab.
        sessions[1].onBell?()
        #expect(isMarked(fixture, meadow))
        try maximize(fixture, meadow)
        #expect(fixture.hooks(id, screen: screen).maximizedBell(rail: nil) == nil)
        fixture.close()
    }

    /// The click goes the rail tile's way: the rail's switcher (the coordinator) makes the project active in its
    /// window; once that project was looked at and the first one is shown again, the button is gone.
    @Test func clickingMakesTheRingingProjectActiveAndTheButtonGoesWithTheMark() async throws {
        let sessions = [FakeTerminalSession(), FakeTerminalSession(), FakeTerminalSession()]
        let (fixture, id) = await window([harbor, lantern, meadow], sessions: sessions)
        sessions[1].onBell?() // Lantern.
        sessions[0].onBell?() // Harbor, first in rail order.
        try maximize(fixture, meadow)
        let rail = ProjectRailViewModel(
            source: fixture.workspaces, switcher: fixture.coordinator, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: FakeProjectRailAnnouncer(), logger: Logger(subsystem: "kite.tests", category: "BellJump")
        )
        let jump = try #require(fixture.hooks(id).maximizedBell(rail: rail))
        #expect(jump.project == harbor)
        jump.activate()
        #expect(fixture.windows.activeProject(in: id) == harbor)
        #expect(fixture.appKit.switches == [.init(target: harbor, source: meadow)])
        fixture.hooks(id).applyVisibility() // Harbor is in view: its mark clears.
        #expect(!isMarked(fixture, harbor))

        fixture.windows.activate(meadow, in: id)
        fixture.hooks(id).applyVisibility()
        #expect(fixture.hooks(id).maximizedBell(rail: rail)?.project == lantern, "the next ringing project")
        fixture.windows.activate(lantern, in: id)
        fixture.hooks(id).applyVisibility()
        fixture.windows.activate(meadow, in: id)
        fixture.hooks(id).applyVisibility()
        #expect(fixture.hooks(id).maximizedBell(rail: rail) == nil, "no other project has a mark")
        fixture.close()
    }

    // MARK: Label

    @Test func labelNamesTheProjectInEnglishAndVietnamese() throws {
        let jump = TerminalBellJump(project: harbor, projectName: "harbor") {}
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(jump.label(bundle: english, locale: Locale(identifier: "en")) == "Terminal bell in harbor")
        #expect(jump
            .label(bundle: vietnamese, locale: Locale(identifier: "vi")) == "Chuông terminal đã reo trong harbor")
    }
}
