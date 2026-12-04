import AppKit
@testable import Kite
import Testing

/// DRAGTABS (PO on 0.1.9: dragging a file tab moved the whole window and never reordered it). The editor tab band is
/// the window's title-bar row, and the window server ran a drag there as a window move: the region of views that block
/// a window move left the chips out (see `WindowMoveBlockerView`). Every chip in that row (a file tab, a terminal tab
/// in the editor area, the maximized terminal panel's pill) and the Info button now has a `WindowMoveBlockerView`
/// behind it, which holds the window not movable while the pointer is over it; empty strip space has none and still
/// moves the window.
/// Tracking-area events are sent to the blockers directly (synthetic moves do not drive tracking areas).
@MainActor
@Suite(.serialized)
struct TabStripWindowMoveTests {
    private func shown(_ harness: TopRowHarness) async throws -> NSWindow {
        let window = harness.window
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        return window
    }

    /// The chip blockers whose frames cross the title-bar row, left to right.
    private func rowBlockers(in harness: TopRowHarness) throws -> [(view: WindowMoveBlockerView, frame: NSRect)] {
        let row = try harness.topRowPoint(x: 0).y
        return harness.views(of: WindowMoveBlockerView.self)
            .filter { $0.frame.minY <= row && row <= $0.frame.maxY && $0.frame.width > 0 }
            .sorted { $0.frame.minX < $1.frame.minX }
    }

    private func event(in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: .mouseMoved, location: .zero, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 0, pressure: 0
        ))
    }

    @Test func theFileTabIsCoveredAndHoldsTheWindowWhileThePointerIsOverIt() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let editor = try harness.editorFrame()
        let tab = try harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2)
        let blocker = try #require(harness.views(of: WindowMoveBlockerView.self).first { $0.frame.contains(tab) })
        #expect(window.isMovable)
        try blocker.view.mouseEntered(with: event(in: window))
        #expect(!window.isMovable, "a drag on the file tab would move the window")
        try blocker.view.mouseExited(with: event(in: window))
        #expect(window.isMovable, "off the tab the title bar moves the window again")
        // Empty strip space is not covered: it still moves the window.
        let empty = try #require(harness.dragViews().first)
        let emptyPoint = try harness.topRowPoint(x: empty.frame.midX)
        #expect(harness.views(of: WindowMoveBlockerView.self).allSatisfy { !$0.frame.contains(emptyPoint) })
        await harness.close()
    }

    /// The Info button at the strip's trailing end is covered too (a press there is the button's, not a window move).
    @Test func theInfoButtonHoldsTheWindowWhileThePointerIsOverIt() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let blockers = try rowBlockers(in: harness)
        try #require(blockers.count == 2, "the file chip and the Info button")
        let info = blockers[1]
        let editor = try harness.editorFrame()
        #expect(info.frame.minX > editor.midX, "the trailing one is the Info button")
        try info.view.mouseEntered(with: event(in: window))
        #expect(!window.isMovable, "a drag on the Info button would move the window")
        try info.view.mouseExited(with: event(in: window))
        #expect(window.isMovable)
        await harness.close()
    }

    @Test func movingStraightFromOneChipToTheNextKeepsTheHold() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.workspace.terminal.newTabInEditorArea()
        #expect(await Poll.until { harness.workspace.editorTabs.tabs.count == 2 })
        let window = try await shown(harness)
        let blockers = try rowBlockers(in: harness)
        try #require(blockers.count >= 2, "the file chip and the terminal chip first")
        let (file, terminal) = (blockers[0].view, blockers[1].view)
        try file.mouseEntered(with: event(in: window))
        try terminal.mouseEntered(with: event(in: window)) // The next chip's enter before the last one's exit.
        try file.mouseExited(with: event(in: window))
        #expect(!window.isMovable, "still over the terminal chip")
        try terminal.mouseExited(with: event(in: window))
        #expect(window.isMovable)
        await harness.close()
    }

    @Test func aChipClosedUnderThePointerReleasesTheWindow() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let blocker = try #require(rowBlockers(in: harness).first?.view)
        try blocker.mouseEntered(with: event(in: window))
        #expect(!window.isMovable)
        let id = try #require(harness.workspace.editorTabs.activeTabID)
        await harness.workspace.editorTabs.close(id)
        #expect(await Poll.until { blocker.window == nil }, "the chip left the window")
        #expect(window.isMovable, "no exit comes for a chip that is gone; the window moves again")
        await harness.close()
    }

    @Test func theMaximizedTerminalPanelsPillIsCovered() async throws {
        let harness = try await TopRowHarness.make(opensFile: false)
        harness.workspace.terminal.newTab()
        #expect(await Poll.until { !harness.workspace.terminal.panelTabs.isEmpty })
        harness.workspace.toggleTerminalMaximized()
        let window = try await shown(harness)
        let pill = try #require(rowBlockers(in: harness).first?.view, "the maximized panel's pill in the title-bar row")
        try pill.mouseEntered(with: event(in: window))
        #expect(!window.isMovable, "a drag on the pill would move the window")
        try pill.mouseExited(with: event(in: window))
        #expect(window.isMovable)
        await harness.close()
    }

    /// A window that was not movable to begin with stays so when the last hold goes.
    @Test func holdsRestoreOnlyAMovableWindow() {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isMovable = false
        let holds = WindowMoveHolds.of(window)
        holds.take()
        holds.drop()
        #expect(!window.isMovable)
        #expect(WindowMoveHolds.of(window) === holds, "one set of holds per window")
        holds.drop() // An extra drop is ignored.
        #expect(holds.count == 0)
    }
}
