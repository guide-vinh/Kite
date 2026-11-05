import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The cursor style comes from the emulator (DECSCUSR) through `TerminalFrame`; a style change alone is a cursor
/// change (TE-REN-09).
@MainActor
struct TerminalCursorStyleFrameTests {
    private static let size = CGSize(width: 400, height: 300)

    private static func decscusr(_ parameter: Int) -> [UInt8] {
        Array("\u{1B}[\(parameter) q".utf8)
    }

    @Test func frameCarriesTheEmulatorsStyle() {
        let engine = TerminalEngine(columns: 10, rows: 3)
        #expect(engine.takeFrame().cursorStyle == TerminalDefaults.cursorStyle)
        engine.feed(Self.decscusr(RenderTestSupport.steadyUnderline))
        #expect(engine.takeFrame().cursorStyle == ScreenCursorStyle(shape: .underline, blinking: false))
    }

    @Test func styleChangeAloneProducesANonEmptyFrame() {
        let engine = TerminalEngine(columns: 10, rows: 3)
        _ = engine.takeFrame()
        #expect(engine.takeFrame().isEmpty)
        engine.feed(Self.decscusr(RenderTestSupport.blinkingBar))
        let frame = engine.takeFrame()
        #expect(frame.cursorChanged)
        #expect(frame.renderRows.isEmpty)
        #expect(!frame.isEmpty)
        // The same style again is no change.
        engine.feed(Self.decscusr(RenderTestSupport.blinkingBar))
        #expect(engine.takeFrame().isEmpty)
    }

    @Test func styleChangeInvalidatesTheCursorRowAndStopsOrStartsTheBlink() throws {
        let engine = TerminalEngine(columns: 10, rows: 3)
        let view = try RenderTestSupport.view(engine: engine, size: Self.size)
        // Stand-in for a key window (tests never make a real window key).
        view.blink.isWindowKey = true
        view.renderNextFrame()
        #expect(view.blinkTimer != nil, "the default style blinks")
        engine.feed(Array("\u{1B}[2;1H".utf8))
        view.renderNextFrame()
        engine.feed(Self.decscusr(RenderTestSupport.steadyBlock))
        view.renderNextFrame()
        let height = view.renderer.metrics.cellHeight
        #expect(view.lastInvalidatedRects == [CGRect(x: 0, y: height, width: view.bounds.width, height: height)])
        #expect(view.cursorStyle == ScreenCursorStyle(shape: .block, blinking: false))
        #expect(view.blinkTimer == nil)
        #expect(view.cursorDrawState?.shape == .block)
        engine.feed(Self.decscusr(RenderTestSupport.blinkingBar))
        view.renderNextFrame()
        #expect(view.blinkTimer != nil)
        #expect(view.cursorDrawState?.shape == .bar)
    }
}
