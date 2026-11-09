import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// The bell in the tabs (Q10): "in view" and every way a tab comes into view, per tab, and across a restart.
/// Fake sessions (`simulateBell`); time and Reduce Motion are injected, nothing sleeps.
@MainActor
struct TerminalTabBellTests {
    private final class Clock {
        var now = ContinuousClock.now

        func advance() {
            now += .seconds(5)
        }
    }

    private func viewModel(
        count: Int,
        reduceMotion: Bool = false
    ) async throws -> (TerminalTabsViewModel, [FakeTerminalSession], Clock) {
        let fixture = TerminalTestFixture()
        let sessions = (0 ..< count).map { _ in FakeTerminalSession() }
        fixture.sessionProvider.queued = sessions
        let terminal = await fixture.makeActivatedViewModel()
        for _ in 1 ..< count {
            terminal.newTab()
        }
        let clock = Clock()
        terminal.bellClock = { clock.now }
        terminal.bellReduceMotion = { reduceMotion }
        try terminal.select(id: #require(terminal.tabs.first?.id))
        return (terminal, sessions, clock)
    }

    @Test func aBellInTheSelectedTabFlashesWithoutAMark() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[0].simulateBell()
        #expect(terminal.tabs[0].bell.flashGeneration == 1)
        #expect(!terminal.tabs[0].bell.isMarked)
    }

    @Test func aBellInAnotherTabFlashesAndKeepsTheMarkUntilItIsSelected() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[1].simulateBell()
        #expect(terminal.tabs[1].bell.flashGeneration == 1)
        #expect(terminal.tabs[1].bell.isMarked)
        terminal.select(id: terminal.tabs[1].id)
        #expect(!terminal.tabs[1].bell.isMarked)
    }

    @Test func aNoisyTabDoesNotSilenceAnother() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[1].simulateBell()
        sessions[1].simulateBell()
        sessions[0].simulateBell()
        #expect(terminal.tabs[1].bell.flashGeneration == 1)
        #expect(terminal.tabs[0].bell.flashGeneration == 1)
    }

    @Test func closingTheTabBesideItBringsTheMarkedTabIntoViewAndClearsIt() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[1].simulateBell()
        let marked = terminal.tabs[1]
        terminal.closeTab(id: terminal.tabs[0].id)
        #expect(terminal.selectedTabID == marked.id)
        #expect(!marked.bell.isMarked)
    }

    @Test func closingAMarkedTabDropsIt() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[1].simulateBell()
        terminal.closeTab(id: terminal.tabs[1].id)
        #expect(terminal.tabs.count == 1)
    }

    @Test func aBellWhileThePanelIsHiddenMarksWithoutAFlashAndShowingThePanelClearsIt() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 1)
        terminal.setPanelShown(false)
        sessions[0].simulateBell()
        #expect(terminal.tabs[0].bell.isMarked)
        #expect(terminal.tabs[0].bell.flashGeneration == 0)
        terminal.setPanelShown(true)
        #expect(!terminal.tabs[0].bell.isMarked)
    }

    @Test func aBellWhileTheWindowIsOffScreenMarksAndComingBackClearsIt() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 1)
        terminal.setWindowOnScreen(false)
        sessions[0].simulateBell()
        #expect(terminal.tabs[0].bell.isMarked)
        terminal.setWindowOnScreen(true)
        #expect(!terminal.tabs[0].bell.isMarked)
    }

    /// The mark of a tab that is not selected stays while the panel comes and goes: that tab did not come into view.
    @Test func thePanelComingBackDoesNotClearAnotherTabsMark() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2)
        sessions[1].simulateBell()
        terminal.setPanelShown(false)
        terminal.setPanelShown(true)
        #expect(terminal.tabs[1].bell.isMarked)
    }

    /// With Reduce Motion a tab in view has no flash; the mark stays until the next input or the next viewing.
    @Test func reduceMotionInViewMarksAndInputClears() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 1, reduceMotion: true)
        sessions[0].simulateBell()
        #expect(terminal.tabs[0].bell.isMarked)
        #expect(terminal.tabs[0].bell.flashGeneration == 0)
        sessions[0].simulateUserInput()
        #expect(!terminal.tabs[0].bell.isMarked)
    }

    @Test func reduceMotionInViewMarkClearsOnTheNextViewing() async throws {
        let (terminal, sessions, _) = try await viewModel(count: 2, reduceMotion: true)
        sessions[0].simulateBell()
        terminal.select(id: terminal.tabs[1].id)
        #expect(terminal.tabs[0].bell.isMarked)
        terminal.select(id: terminal.tabs[0].id)
        #expect(!terminal.tabs[0].bell.isMarked)
    }

    @Test func aRestartDropsTheMarkAndLateBellsOfTheOldSessionAreIgnored() async throws {
        let fixture = TerminalTestFixture()
        let old = FakeTerminalSession()
        let new = FakeTerminalSession()
        fixture.sessionProvider.queued = [old, new]
        let terminal = await fixture.makeActivatedViewModel()
        terminal.bellReduceMotion = { true }
        let tab = try #require(terminal.tabs.first)
        old.simulateBell()
        #expect(tab.bell.isMarked)
        old.simulateExit(.exited(0))
        terminal.restart(id: tab.id)
        #expect(!tab.bell.isMarked)
        old.simulateBell()
        #expect(!tab.bell.isMarked)
    }

    /// The rate limit outlasts the flash: a stream of bells never animates continuously.
    @Test func theFlashIsShorterThanTheRateLimit() {
        let flash = Duration.seconds(Timing.terminalBellFlashRise + Timing.terminalBellFlashFall)
        #expect(flash < TerminalBellState().minimumInterval)
    }
}
