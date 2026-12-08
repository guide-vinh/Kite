import AppKit
@testable import Kite
import Testing

/// DRAGTABS (PO on 0.1.9: dragging a file tab moved the whole window and never reordered it; the 0.1.9 fix's hover
/// hold still let a real-pointer drag move it, DT.pointer 2026-12-04 11:07). The editor tab band is the window's
/// title-bar row, where the window server moves the window by the window's drag region. Every chip in that row (a file
/// tab, a terminal tab in the editor area, the maximized terminal panel's pill) and the Info button now has a
/// `TitlebarDragShield` over it in the frame view, which takes its area out of that region
/// (`WindowDragRegionProbe`), with or without a hover first; clicks still reach the chip; empty strip space still
/// moves the window.
@MainActor
@Suite(.serialized)
struct TabStripWindowMoveTests {
    private func shown(_ harness: TopRowHarness) async throws -> NSWindow {
        let window = harness.window
        window.orderFront(nil)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        window.update() // One window update: the blockers place their shields.
        return window
    }

    /// The blockers whose views cross the title-bar row, left to right.
    private func rowBlockers(in harness: TopRowHarness) throws -> [(view: WindowMoveBlockerView, frame: NSRect)] {
        let row = try harness.topRowPoint(x: 0).y
        return harness.views(of: WindowMoveBlockerView.self)
            .filter { $0.frame.minY <= row && row <= $0.frame.maxY && $0.frame.width > 0 }
            .sorted { $0.frame.minX < $1.frame.minX }
    }

    private func centre(_ frame: NSRect, row: NSPoint) -> NSPoint {
        NSPoint(x: frame.midX, y: row.y)
    }

    private func press(at point: NSPoint, in window: NSWindow) throws {
        for type in [NSEvent.EventType.leftMouseUp, .leftMouseDown] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            ))
            if type == .leftMouseUp {
                window.postEvent(event, atStart: false)
            } else {
                window.sendEvent(event)
            }
        }
    }

    @Test func aFileTabIsOutOfTheDragRegionWithoutAnyHoverAndEmptySpaceIsIn() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let editor = try harness.editorFrame()
        let tab = try harness.topRowPoint(x: editor.minX + Layout.editorTabMinWidth.base / 2)
        // A press straight on the tab, no mouse-entered or move before it (a real drag can start that way).
        let frame = window.frame
        try press(at: tab, in: window)
        #expect(window.frame == frame)
        #expect(try WindowDragRegionProbe.blocksMove(at: tab, in: window), "a drag on the file tab moves the window")
        // The press still reaches the tab's content, not the shield.
        let hit = try #require(harness.hit(at: tab))
        #expect(!(hit is TitlebarDragShield) && !(hit is WindowMoveBlockerView))
        #expect(try hit.isDescendant(of: #require(window.contentView)))
        // The shields never take the keyboard.
        let titlebar = window.standardWindowButton(.closeButton)?.superview
        let shields = titlebar?.subviews.compactMap { $0 as? TitlebarDragShield } ?? []
        #expect(!shields.isEmpty)
        for shield in shields {
            #expect(!shield.canBecomeKeyView)
            _ = window.makeFirstResponder(shield) // Refused: the shield never becomes first responder.
            #expect(window.firstResponder !== shield)
        }
        // Empty strip space still moves the window.
        let empty = try #require(harness.dragViews().first)
        #expect(try !WindowDragRegionProbe.blocksMove(at: harness.topRowPoint(x: empty.frame.midX), in: window))
        await harness.close()
    }

    @Test func theInfoButtonAndTheTerminalPanelToggleAreOutOfTheDragRegion() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let blockers = try rowBlockers(in: harness)
        try #require(blockers.count == 3, "the file chip, the Info button and the terminal panel's toggle")
        for button in blockers.dropFirst() {
            #expect(try button.frame.minX > harness.editorFrame().midX, "the trailing ones are the buttons")
            let point = try centre(button.frame, row: harness.topRowPoint(x: 0))
            #expect(try WindowDragRegionProbe.blocksMove(at: point, in: window))
        }
        await harness.close()
    }

    @Test func aTerminalTabInTheEditorAreaIsOutOfTheDragRegion() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.workspace.terminal.newTabInEditorArea()
        #expect(await Poll.until { harness.workspace.editorTabs.tabs.count == 2 })
        let window = try await shown(harness)
        let blockers = try rowBlockers(in: harness)
        try #require(blockers.count >= 2, "the file chip and the terminal chip first")
        let row = try harness.topRowPoint(x: 0)
        for blocker in blockers.prefix(2) {
            #expect(try WindowDragRegionProbe.blocksMove(at: centre(blocker.frame, row: row), in: window))
        }
        await harness.close()
    }

    @Test func aClosedTabTakesItsShieldAlong() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let window = try await shown(harness)
        let blocker = try #require(rowBlockers(in: harness).first)
        let point = try centre(blocker.frame, row: harness.topRowPoint(x: 0))
        #expect(blocker.view.shieldFrame != nil)
        let id = try #require(harness.workspace.editorTabs.activeTabID)
        await harness.workspace.editorTabs.close(id)
        #expect(await Poll.until { blocker.view.window == nil }, "the chip left the window")
        window.update()
        #expect(blocker.view.shieldFrame == nil)
        #expect(try !WindowDragRegionProbe.blocksMove(at: point, in: window), "the empty row moves the window again")
        await harness.close()
    }

    @Test func theMaximizedTerminalPanelsPillIsOutOfTheDragRegion() async throws {
        let harness = try await TopRowHarness.make(opensFile: false)
        harness.workspace.terminal.newTab()
        #expect(await Poll.until { !harness.workspace.terminal.panelTabs.isEmpty })
        harness.workspace.toggleTerminalMaximized()
        let window = try await shown(harness)
        let pill = try #require(rowBlockers(in: harness).first, "the maximized panel's pill in the title-bar row")
        let point = try centre(pill.frame, row: harness.topRowPoint(x: 0))
        #expect(try WindowDragRegionProbe.blocksMove(at: point, in: window))
        await harness.close()
    }
}
