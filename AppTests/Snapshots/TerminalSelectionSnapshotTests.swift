import AppKit
@testable import Kite
@testable import TerminalKit
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief SEL1: the real project window (`TerminalFirstWindow`, real
/// Kite terminal views) showing a Claude-Code-like session with a live spinner region at the bottom. A real mouse drag
/// selects two transcript lines, then the program redraws its live region three times (a spinner tick each, line feeds
/// between its rows, fed to the engine); the selection is still shown. Medium and Extra Large text,
/// English and Vietnamese, light and dark: `sel-kept-<size>-<en|vi>-<light|dark>.png`. Kite Sky.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct TerminalSelectionSnapshotTests {
    private static let spinner = ["⠋", "⠙", "⠹", "⠸"]
    /// Transcript rows the drag covers (0-based screen rows of `ClaudeCodeSampleOutput.sessionText`).
    private static let dragRows = (first: 6, last: 7)
    private static let dragEndColumn = 30
    private static let redrawTicks = 1 ... 3

    private static func liveRegion(tick: Int) -> [String] {
        ["\(spinner[tick % spinner.count]) Working… (\(tick)s)", "> ", "  ? for shortcuts"]
    }

    private static var sample: String {
        ClaudeCodeSampleOutput.sessionText + "\r\n" + liveRegion(tick: 0).joined(separator: "\r\n")
    }

    private static func redraw(tick: Int) -> String {
        let lines = liveRegion(tick: tick)
        let erase = String(repeating: "\u{1B}[2K\u{1B}[1A", count: lines.count - 1) + "\u{1B}[2K\u{1B}[G"
        return erase + lines.joined(separator: "\r\n")
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func selectionKeptAcrossRedraws() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let sizes = TerminalMaximizeSnapshotTests.sizes
        let languages = TerminalMaximizeSnapshotTests.languages
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(sizes) {
            let matrix = matrix.with(size: size, in: sizes)
            for language in matrix.languages(languages) {
                let matrix = matrix.with(language: language, in: languages)
                for (appearanceName, appearance) in matrix.appearances() {
                    let opened = await TerminalFirstWindow.open(
                        size: size, language: language, appearance: appearance,
                        width: .fixed(TerminalReadingSnapshotTests.windowWidth)
                    )
                    try await opened.render(
                        name: "sel-kept-\(size.rawValue)-\(language)", appearance: appearanceName, in: directory,
                        sample: Self.sample, afterFeed: Self.selectThenRedraw
                    )
                }
            }
        }
    }

    /// Drags over the transcript rows of the first visible terminal, then feeds the redraws as program output.
    private static func selectThenRedraw(_ views: [NSView]) async throws {
        let view = try #require(views.compactMap { $0 as? TerminalGridView }.first { $0.window != nil })
        try drag(in: view)
        let selected = try #require(view.selection)
        for tick in redrawTicks {
            view.engine.feed(Array(redraw(tick: tick).utf8))
        }
        view.renderNextFrame()
        #expect(view.selection == selected)
    }

    private static func drag(in view: TerminalGridView) throws {
        let start = try event(.leftMouseDown, column: 0, row: dragRows.first, in: view)
        let end = try event(.leftMouseDragged, column: dragEndColumn, row: dragRows.last, in: view)
        let up = try event(.leftMouseUp, column: dragEndColumn, row: dragRows.last, in: view)
        view.mouseDown(with: start)
        view.mouseDragged(with: end)
        view.mouseUp(with: up)
    }

    private static func event(
        _ type: NSEvent.EventType, column: Int, row: Int, in view: TerminalGridView
    ) throws -> NSEvent {
        let cell = view.renderer.cellRect(row: row, column: column, span: 1)
        let window = try #require(view.window)
        return try #require(NSEvent.mouseEvent(
            with: type, location: view.convert(CGPoint(x: cell.midX, y: cell.midY), to: nil), modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber, context: nil,
            eventNumber: 0, clickCount: 1, pressure: 1
        ))
    }
}
