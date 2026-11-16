import AppKit
@testable import TerminalKit
import Testing

/// Copy on select on the SwiftTerm view (FR-TERM-30), with real mouse events on the session's view in a window (no
/// process) and a private pasteboard: with the setting on, the end of a drag and a double or triple click copy
/// exactly what SwiftTerm's Copy copies (`getSelection()`); a plain click and Select All do not; off copies nothing.
@MainActor
struct SwiftTermCopyOnSelectTests {
    private static let kept = "kept"

    @MainActor
    private final class Harness {
        let input: TerminalInputHarness
        let pasteboard = NSPasteboard(name: NSPasteboard.Name("kite.test.\(UUID().uuidString)"))

        var view: KiteTerminalView {
            input.session.terminalView
        }

        init(copiesOnSelect: Bool) throws {
            input = try TerminalInputHarness(mode: .legacy)
            input.feed("alpha beta gamma\r\nsecond line")
            input.session.terminalView.inputBehavior = { TerminalInputBehavior(copiesOnSelect: copiesOnSelect) }
            input.session.terminalView.selectionPasteboard = pasteboard
            pasteboard.clearContents()
            pasteboard.setString(SwiftTermCopyOnSelectTests.kept, forType: .string)
        }

        deinit {
            MainActor.assumeIsolated {
                pasteboard.releaseGlobally()
            }
        }

        var copied: String? {
            pasteboard.string(forType: .string)
        }

        /// The middle of cell (`column`, `row`) in window coordinates (SwiftTerm's view is not flipped).
        private func location(column: Double, row: Double) -> NSPoint {
            let terminal = view.getTerminal()
            let size = view.getOptimalFrameSize()
            let cellWidth = size.width / CGFloat(terminal.cols)
            let cellHeight = size.height / CGFloat(terminal.rows)
            let point = NSPoint(x: column * cellWidth, y: view.frame.height - row * cellHeight)
            return view.convert(point, to: nil)
        }

        private func event(
            _ type: NSEvent.EventType, column: Double, row: Double, clickCount: Int, modifiers: NSEvent.ModifierFlags
        ) throws -> NSEvent {
            try #require(NSEvent.mouseEvent(
                with: type, location: location(column: column, row: row), modifierFlags: modifiers,
                timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: input.window.windowNumber,
                context: nil, eventNumber: 0, clickCount: clickCount, pressure: 1
            ))
        }

        /// Press at `start`, drag through `points`, release at the last point (cells; 0.5 is a cell's middle).
        func drag(
            from start: (Double, Double), through points: [(Double, Double)], clickCount: Int = 1,
            modifiers: NSEvent.ModifierFlags = []
        ) throws {
            try view.mouseDown(with: event(
                .leftMouseDown,
                column: start.0,
                row: start.1,
                clickCount: clickCount,
                modifiers: modifiers
            ))
            for point in points {
                try view.mouseDragged(with: event(
                    .leftMouseDragged,
                    column: point.0,
                    row: point.1,
                    clickCount: clickCount,
                    modifiers: modifiers
                ))
            }
            let end = points.last ?? start
            try view.mouseUp(with: event(
                .leftMouseUp,
                column: end.0,
                row: end.1,
                clickCount: clickCount,
                modifiers: modifiers
            ))
        }

        /// A press and release at one point; `clicks` > 1 plays the whole series (1, 2, …) as AppKit delivers it.
        func click(column: Double, row: Double, clicks: Int = 1, modifiers: NSEvent.ModifierFlags = []) throws {
            for count in 1 ... clicks {
                try drag(from: (column, row), through: [], clickCount: count, modifiers: modifiers)
            }
        }
    }

    @Test func dragCopiesWhenOn() throws {
        let harness = try Harness(copiesOnSelect: true)
        try harness.drag(from: (0.5, 0.5), through: [(0.5, 0.5), (3.5, 0.5), (4.5, 0.5)])
        let selected = try #require(harness.view.getSelection())
        #expect(!selected.isEmpty)
        #expect(harness.copied == selected)
        #expect(selected.hasPrefix("alph"))
        #expect(harness.pasteboard.types == PlainStringPasteboard.types)
    }

    @Test func doubleAndTripleClickCopyWhenOn() throws {
        let harness = try Harness(copiesOnSelect: true)
        try harness.click(column: 7.5, row: 0.5, clicks: 2)
        #expect(harness.copied == "beta")
        try harness.click(column: 7.5, row: 0.5, clicks: 3)
        let line = try #require(harness.view.getSelection())
        #expect(harness.copied == line)
        #expect(line.hasPrefix("alpha beta gamma"))
    }

    @Test func plainClickDoesNotCopy() throws {
        let harness = try Harness(copiesOnSelect: true)
        try harness.click(column: 2.5, row: 0.5)
        #expect(harness.copied == SwiftTermCopyOnSelectTests.kept)
    }

    @Test func nothingIsCopiedWhenOff() throws {
        let harness = try Harness(copiesOnSelect: false)
        try harness.drag(from: (0.5, 0.5), through: [(0.5, 0.5), (4.5, 0.5)])
        try harness.click(column: 7.5, row: 0.5, clicks: 2)
        #expect(harness.view.selectionActive)
        #expect(harness.copied == SwiftTermCopyOnSelectTests.kept)
    }

    @Test(arguments: [true, false])
    func selectAllDoesNotCopy(setting: Bool) throws {
        let harness = try Harness(copiesOnSelect: setting)
        harness.view.selectAll(nil)
        #expect(harness.view.selectionActive)
        #expect(harness.copied == SwiftTermCopyOnSelectTests.kept)
    }

    /// The view reads the behaviour at each selection: a Settings change reaches an open tab.
    @Test func switchChangeAppliesToTheOpenView() throws {
        let setting = InputBehaviorSwitch()
        let harness = try Harness(copiesOnSelect: false)
        harness.view.inputBehavior = setting.read
        try harness.click(column: 7.5, row: 0.5, clicks: 2)
        #expect(harness.copied == SwiftTermCopyOnSelectTests.kept)
        setting.value.copiesOnSelect = true
        try harness.click(column: 13.5, row: 0.5, clicks: 2)
        #expect(harness.copied == "gamma")
    }
}
