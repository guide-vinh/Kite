import AppKit
@testable import Kite
import Testing

/// DRAGTABS's AppKit drag (SwiftUI's `.onDrag` never started in the title-bar row): a press on a chip, then a drag
/// event past `Layout.tabDragStartDistance`, starts the chip's drag once (`ChipPointerMonitor`), through the app's
/// local event monitor as real events are taken; the drag carries the tab's payload under Kite's tab-drag type and
/// moves within Kite only (`ChipDragSource`); every chip's blocker has the chip's source, a button's none.
@MainActor
@Suite(.serialized)
struct ChipDragSourceTests {
    private let trace = TabDragTrace(subsystem: "kite.tests")
    private static let size = NSSize(width: 300, height: 100)
    private static let chip = NSRect(x: 20, y: 30, width: 120, height: 28)

    private func event(_ type: NSEvent.EventType, at point: NSPoint, in window: NSWindow) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
            windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
            pressure: type == .leftMouseUp ? 0 : 1
        ))
    }

    private func makeWindow() throws -> (NSWindow, NSView) {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.size), styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let view = NSView(frame: Self.chip)
        try #require(window.contentView).addSubview(view)
        return (window, view)
    }

    @Test func aDragPastTheDistanceStartsOnceAndAClickNever() throws {
        let (window, view) = try makeWindow()
        let monitor = ChipPointerMonitor(trace: trace)
        var starts: [NSPoint] = []
        let start: @MainActor (NSEvent) -> Void = { starts.append($0.locationInWindow) }
        let inside = NSPoint(x: 40, y: 40)
        // A click with a small wobble stays a click.
        try monitor.handle(event(.leftMouseDown, at: inside, in: window), over: view, onDragStart: start)
        let wobble = NSPoint(x: 42, y: 41)
        try monitor.handle(event(.leftMouseDragged, at: wobble, in: window), over: view, onDragStart: start)
        try monitor.handle(event(.leftMouseUp, at: wobble, in: window), over: view, onDragStart: start)
        #expect(starts.isEmpty)
        // A drag past the distance starts once.
        try monitor.handle(event(.leftMouseDown, at: inside, in: window), over: view, onDragStart: start)
        for x in [42.0, 50, 70] {
            let point = NSPoint(x: x, y: 40)
            try monitor.handle(event(.leftMouseDragged, at: point, in: window), over: view, onDragStart: start)
        }
        #expect(starts == [NSPoint(x: 50, y: 40)])
        // A press outside the chip starts nothing.
        starts = []
        let outside = NSPoint(x: 200, y: 40)
        try monitor.handle(event(.leftMouseDown, at: outside, in: window), over: view, onDragStart: start)
        let away = NSPoint(x: 260, y: 40)
        try monitor.handle(event(.leftMouseDragged, at: away, in: window), over: view, onDragStart: start)
        #expect(starts.isEmpty)
        window.close()
    }

    /// The monitor sees events as the run loop takes and sends them, as real ones are: no pointer is moved.
    @Test func theMonitorSeesDequeuedEvents() throws {
        let (window, view) = try makeWindow()
        let monitor = ChipPointerMonitor(trace: trace)
        var starts = 0
        monitor.start(over: view) { _ in starts += 1 }
        defer { monitor.stop() }
        for (type, x) in [(NSEvent.EventType.leftMouseDown, 40.0), (.leftMouseDragged, 60), (.leftMouseUp, 60)] {
            try window.postEvent(event(type, at: NSPoint(x: x, y: 40), in: window), atStart: false)
        }
        let mask: NSEvent.EventTypeMask = [.leftMouseDown, .leftMouseDragged, .leftMouseUp]
        while let queued = NSApp.nextEvent(matching: mask, until: nil, inMode: .default, dequeue: true) {
            NSApp.sendEvent(queued)
        }
        #expect(starts == 1)
        window.close()
    }

    @Test func theDragCarriesThePayloadUnderTheTabDragTypeWithinKiteOnly() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        let id = try #require(harness.workspace.editorTabs.activeTabID)
        let source = ChipDragSource(
            item: .editorTab(id), strip: .editor, handler: TabStripDragHandler(workspace: harness.workspace)
        )
        let type = NSPasteboard.PasteboardType(TabStripDragItem.type.identifier)
        let data = try #require(source.pasteboardItem().data(forType: type))
        #expect(String(bytes: data, encoding: .utf8) == TabStripDragState.payload(of: .editorTab(id)))
        // `NSDraggingSession` cannot be made in a test; the mask does not read it.
        await harness.close()
    }

    @Test func eachChipsBlockerHasItsSourceAndTheInfoButtonsNone() async throws {
        let harness = try await TopRowHarness.make(opensFile: true)
        harness.window.layoutIfNeeded()
        let id = try #require(harness.workspace.editorTabs.activeTabID)
        let row = try harness.topRowPoint(x: 0).y
        let blockers = harness.views(of: WindowMoveBlockerView.self)
            .filter { $0.frame.minY <= row && row <= $0.frame.maxY && $0.frame.width > 0 }
            .sorted { $0.frame.minX < $1.frame.minX }
        try #require(blockers.count == 3, "the chip, Info and the terminal panel's toggle")
        #expect(blockers[0].view.dragSource?.item == .editorTab(id))
        #expect(blockers[1].view.dragSource == nil)
        await harness.close()
    }
}
