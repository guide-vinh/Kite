import AppKit
@testable import TerminalKit
import Testing

/// The real SwiftTerm session view in a window (no process), fed program output through the view's own output path
/// (`dataReceived`, as the pty reader delivers it) and driven with real mouse events. Bytes the view would send to the
/// program (mouse reports) are recorded by the input harness's spy.
@MainActor
final class SwiftTermSelectionHarness {
    let input: TerminalInputHarness

    var view: KiteTerminalView {
        input.session.terminalView
    }

    var sentBytes: [UInt8] {
        input.bytes
    }

    var selection: String? {
        view.selectionActive ? view.getSelection() : nil
    }

    init() throws {
        input = try TerminalInputHarness(mode: .legacy)
    }

    /// Program output, as one pty read.
    func output(_ text: String) {
        view.dataReceived(slice: Array(text.utf8)[...])
    }

    /// Runs the view's check of the selection after output now. The view queues it 30 ms after output, but in a full
    /// test run the busy main actor can delay that by many seconds; `queuedCheckRunsAfterOutput` covers the queue.
    func settle() {
        view.keepSelectionAfterOutput()
    }

    /// Waits for the check the view queued after output, at most `queueLimit`.
    func waitForQueuedCheck() async throws {
        let deadline = ContinuousClock.now + Self.queueLimit
        repeat {
            try await Task.sleep(for: Self.queueStep)
        } while view.selectionKeeping.isCheckQueued && ContinuousClock.now < deadline
        #expect(!view.selectionKeeping.isCheckQueued)
    }

    private static let queueStep: Duration = .milliseconds(50)
    private static let queueLimit: Duration = .seconds(60)

    /// The middle of cell (`column`, `row` of the visible screen) in window coordinates (SwiftTerm's view is not
    /// flipped); 0.5 is a cell's middle.
    func location(column: Double, row: Double) -> NSPoint {
        let terminal = view.getTerminal()
        let size = view.getOptimalFrameSize()
        let cellWidth = size.width / CGFloat(terminal.cols)
        let cellHeight = size.height / CGFloat(terminal.rows)
        let point = NSPoint(x: column * cellWidth, y: view.frame.height - row * cellHeight)
        return view.convert(point, to: nil)
    }

    func event(
        _ type: NSEvent.EventType, column: Double, row: Double, clickCount: Int = 1,
        modifiers: NSEvent.ModifierFlags = []
    ) throws -> NSEvent {
        try #require(NSEvent.mouseEvent(
            with: type, location: location(column: column, row: row), modifierFlags: modifiers,
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: input.window.windowNumber,
            context: nil, eventNumber: 0, clickCount: clickCount, pressure: 1
        ))
    }

    func press(column: Double, row: Double, clickCount: Int = 1, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDown(with: event(
            .leftMouseDown, column: column, row: row, clickCount: clickCount, modifiers: modifiers
        ))
    }

    func dragTo(column: Double, row: Double, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseDragged(with: event(.leftMouseDragged, column: column, row: row, modifiers: modifiers))
    }

    func release(column: Double, row: Double, clickCount: Int = 1, modifiers: NSEvent.ModifierFlags = []) throws {
        try view.mouseUp(with: event(
            .leftMouseUp, column: column, row: row, clickCount: clickCount, modifiers: modifiers
        ))
    }

    /// Press at `start`, drag through `points`, release at the last one.
    func drag(
        from start: (Double, Double), through points: [(Double, Double)], modifiers: NSEvent.ModifierFlags = []
    ) throws {
        try press(column: start.0, row: start.1, modifiers: modifiers)
        for point in points {
            try dragTo(column: point.0, row: point.1, modifiers: modifiers)
        }
        let end = points.last ?? start
        try release(column: end.0, row: end.1, modifiers: modifiers)
    }

    /// A press and release at one point; `clicks` > 1 plays the series (1, 2, …) as AppKit delivers it.
    func click(column: Double, row: Double, clicks: Int = 1, modifiers: NSEvent.ModifierFlags = []) throws {
        for count in 1 ... clicks {
            try press(column: column, row: row, clickCount: count, modifiers: modifiers)
            try release(column: column, row: row, clickCount: count, modifiers: modifiers)
        }
    }
}
