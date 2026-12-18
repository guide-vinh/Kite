import AppKit
@testable import Kite
import SwiftUI
import Testing

/// G3-B, in two real project windows (`SessionsBoardHost`, fakes only): the card's keys (↑/↓, ↩ jumps to the tab in
/// the other window with its terminal focused, ⌘↩ reviews, Esc closes and gives the keyboard back to the terminal),
/// "Next Session That Needs You" cycling oldest first across the two windows, board updates that never move the
/// keyboard, and the click-to-focus latency of a row (timing budget).
@MainActor
@Suite(.serialized)
struct SessionsBoardHostedTests {
    /// A click on a row until that tab's terminal has the keyboard, in another window: a router jump, a window
    /// forward and a focus move. Measured locally at about 60 to 120 ms; the budget leaves room for a loaded runner.
    private static let clickToFocusBudget: TimeInterval = 0.5
    /// ATTENTION A8: a click on a row of a project shown in the same window (the Split and Tabs contexts of the live
    /// matrix: a router jump and a focus move, no other window) until its terminal has the keyboard: the brief's
    /// 100 ms.
    private static let sameWindowClickToFocusBudget: TimeInterval = 0.1

    private static let up = Shortcut(key: KeyEquivalent.upArrow.character, modifiers: [])
    private static let down = Shortcut(key: KeyEquivalent.downArrow.character, modifiers: [])
    private static let open = Shortcut(key: KeyEquivalent.return.character, modifiers: [])
    private static let escape = Shortcut(key: KeyEquivalent.escape.character, modifiers: [])

    @Test func arrowsMoveTheSelectionAndEscGivesTheKeyboardBack() async throws {
        let host = try await SessionsBoardHost.make()
        let rows = host.board.rows
        let card = try await host.openCard()
        #expect(card.selection == rows.first?.id)
        try await host.press(Self.down)
        #expect(card.selection == rows.last?.id)
        try await host.press(Self.up)
        #expect(card.selection == rows.first?.id)
        try await host.press(Self.escape)
        #expect(!card.isPresented)
        #expect(await Poll.until { host.windows[0].firstResponder === host.terminals[0] }, "back to the terminal")
        await host.close()
    }

    @Test func returnJumpsToTheTabInTheOtherWindowWithItsTerminalFocused() async throws {
        let host = try await SessionsBoardHost.make()
        let card = try await host.openCard()
        try await host.press(Self.down) // Meadow's row.
        try await host.press(Self.open)
        #expect(!card.isPresented)
        #expect(await Poll.until { host.windows[1].firstResponder === host.terminals[1] })
        #expect(host.windows[0].firstResponder !== host.terminals[1])
        await host.close()
    }

    @Test func commandReturnReviewsTheSelectedRowAndClosesTheCard() async throws {
        let host = try await SessionsBoardHost.make()
        let rows = host.board.rows
        let card = try await host.openCard()
        try await host.press(Self.down)
        try await host.press(ShortcutRegistry.sessionsBoardReview)
        #expect(host.recorder.reviewed == [rows[1].target])
        #expect(!card.isPresented)
        #expect(await Poll.until { host.windows[0].firstResponder === host.terminals[0] }, "the keyboard came back")
        await host.close()
    }

    @Test func nextNeedingYouCyclesOldestFirstAcrossTheTwoWindows() async throws {
        let host = try await SessionsBoardHost.make()
        #expect(host.board.hasSessionNeedingYou)
        #expect(host.board.nextNeedingYou())
        #expect(await Poll.until { host.windows[0].firstResponder === host.terminals[0] }, "harbor: the oldest")
        #expect(host.board.nextNeedingYou())
        #expect(await Poll.until { host.windows[1].firstResponder === host.terminals[1] }, "then meadow")
        #expect(host.board.nextNeedingYou())
        #expect(await Poll.until { host.windows[0].firstResponder === host.terminals[0] }, "wraps to harbor")
        host.source.menuBarProjects = []
        #expect(!host.board.hasSessionNeedingYou)
        #expect(!host.board.nextNeedingYou())
        await host.close()
    }

    @Test func boardUpdatesNeverMoveTheKeyboard() async throws {
        let host = try await SessionsBoardHost.make()
        host.board.boardAppeared() // A board on screen somewhere: the clock moves on every update.
        host.windows[1].makeKeyAndOrderFront(nil)
        #expect(await Poll.until { host.windows[1].firstResponder === host.terminals[1] })
        host.source.menuBarProjects = [SessionsBoardHost.harbor].compactMap {
            host.fact($0, state: .working(progress: 30), minutes: 1)
        }
        host.board.refresh()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        host.bothNeedYou() // A session starts waiting.
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(host.windows[1].firstResponder === host.terminals[1])
        #expect(host.windows[0].firstResponder === host.terminals[0])
        let card = try await host.openCard()
        let focused = host.windows[0].firstResponder
        host.source.menuBarProjects = []
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        host.bothNeedYou()
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        #expect(card.isPresented)
        #expect(host.windows[0].firstResponder === focused, "the open card keeps the keyboard")
        host.board.boardDisappeared()
        await host.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aRowClickFocusesItsTabsTerminalWithinTheBudget() async throws {
        let host = try await SessionsBoardHost.make()
        host.source.menuBarProjects = [ // Only meadow waits: its row is first.
            host.fact(SessionsBoardHost.harbor, state: .idle, minutes: 1),
            host.fact(SessionsBoardHost.meadow, state: .needsAttention, minutes: 5),
        ].compactMap(\.self)
        let card = try await host.openCard()
        #expect(host.board.rows.first?.projectURL == SessionsBoardHost.meadow)
        let point = try host.firstRowPoint()
        host.windows[1].makeFirstResponder(nil) // Meadow's terminal must get the keyboard from the click.
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: host.windows[0])
        let focused = await Poll.until(timeout: .seconds(2)) { host.windows[1].firstResponder === host.terminals[1] }
        let seconds = ProcessInfo.processInfo.systemUptime - start
        print("[SessionsBoardHostedTests] click to focus: \(Int(seconds * 1000)) ms") // The report's number.
        #expect(focused, "the click landed on meadow's terminal")
        #expect(!card.isPresented, "card \(String(describing: host.cardFrame.frame)), click \(point)")
        #expect(seconds < Self.clickToFocusBudget, "click to focus: \(Int(seconds * 1000)) ms")
        await host.close()
    }

    @Test(.tags(.timingBudget), .runsTimingBudget)
    func aRowClickInTheSameWindowFocusesItsTerminalWithinTheBudget() async throws {
        let host = try await SessionsBoardHost.make()
        host.source.menuBarProjects = [ // Only harbor waits: its row is first; its window holds the card.
            host.fact(SessionsBoardHost.harbor, state: .needsAttention, minutes: 5),
            host.fact(SessionsBoardHost.meadow, state: .idle, minutes: 1),
        ].compactMap(\.self)
        let card = try await host.openCard()
        #expect(host.board.rows.first?.projectURL == SessionsBoardHost.harbor)
        #expect(host.windows[0].firstResponder !== host.terminals[0], "the open card has the keyboard")
        let point = try host.firstRowPoint()
        let start = ProcessInfo.processInfo.systemUptime
        try FirstClickProbe.click(at: point, in: host.windows[0])
        let focused = await Poll.until(timeout: .seconds(2)) { host.windows[0].firstResponder === host.terminals[0] }
        let seconds = ProcessInfo.processInfo.systemUptime - start
        print("[SessionsBoardHostedTests] same-window click to focus: \(Int(seconds * 1000)) ms") // The report's
        // number.
        #expect(focused, "the click landed on harbor's terminal")
        #expect(!card.isPresented)
        #expect(seconds < Self.sameWindowClickToFocusBudget, "click to focus: \(Int(seconds * 1000)) ms")
        await host.close()
    }
}
