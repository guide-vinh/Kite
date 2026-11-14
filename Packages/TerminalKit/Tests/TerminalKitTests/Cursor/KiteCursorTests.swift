import AppKit
import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Engine: Kite. The cursor the user chose (brief 50 W3, FR-TERM-31/32) on a session's real view in a window, as
/// first responder: the shape and blink from Settings, a program's DECSCUSR over it until DECSCUSR 0, and the hollow,
/// steady cursor without focus. The renderer's pixels per shape are `TerminalCursorDrawTests`'.
@MainActor
struct KiteCursorTests {
    private static let bar = TerminalCursorSetting(shape: .bar, blinks: true)
    private static let underline = TerminalCursorSetting(shape: .underline, blinks: false)

    @Test(arguments: [
        (TerminalCursorShape.block, ScreenCursorShape.block),
        (.bar, .bar),
        (.underline, .underline),
    ])
    func eachShapeAndBlinkComesFromTheSetting(shape: TerminalCursorShape, drawn: ScreenCursorShape) throws {
        for blinks in [true, false] {
            let harness = try KiteCursorHarness(cursor: TerminalCursorSetting(shape: shape, blinks: blinks))
            #expect(harness.engineStyle == ScreenCursorStyle(shape: drawn, blinking: blinks))
            #expect(harness.drawn?.shape == drawn)
            #expect(harness.drawn?.isHollow == false)
            #expect(harness.view.blink.isRunning == blinks)
        }
    }

    @Test func aSettingChangeReachesTheOpenView() throws {
        let harness = try KiteCursorHarness()
        harness.apply(Self.underline)
        #expect(harness.drawn?.shape == .underline)
        #expect(!harness.view.blink.isRunning)
        harness.apply(Self.bar)
        #expect(harness.drawn?.shape == .bar)
        #expect(harness.view.blink.isRunning)
    }

    @Test func aProgramsStyleWinsUntilItResetsToTheSetting() throws {
        let harness = try KiteCursorHarness(cursor: Self.bar)
        harness.output("\u{1B}[2 q")
        #expect(harness.drawn?.shape == .block)
        harness.apply(Self.underline)
        #expect(harness.drawn?.shape == .block, "the program's style stays over a setting change")
        #expect(!harness.view.blink.isRunning)
        harness.output("\u{1B}[0 q")
        #expect(harness.engineStyle == TerminalCursorStyleMapping.screenStyle(Self.underline))
        #expect(harness.drawn?.shape == .underline)
    }

    @Test func reduceMotionStopsTheBlinkOfTheSettingAndOfAProgram() throws {
        let engine = TerminalEngine(columns: 10, rows: 3)
        engine.setDefaultCursorStyle(TerminalCursorStyleMapping.screenStyle(Self.bar))
        let view = try RenderTestSupport.view(engine: engine, size: CGSize(width: 200, height: 80), reduceMotion: true)
        let window = SettableKeyWindow(frame: NSRect(x: 0, y: 0, width: 200, height: 80))
        window.contentView = view
        window.makeFirstResponder(view)
        defer { window.contentView = nil }
        view.renderNextFrame()
        #expect(view.cursorStyle == ScreenCursorStyle(shape: .bar, blinking: true))
        #expect(!view.blink.isRunning)
        #expect(view.blinkTimer == nil)
        engine.feed(Array("\u{1B}[3 q".utf8)) // a blinking underline
        view.renderNextFrame()
        #expect(view.cursorDrawState?.shape == .underline)
        #expect(!view.blink.isRunning)
    }

    @Test(arguments: [TerminalCursorShape.block, .bar, .underline])
    func anotherFirstResponderMakesItHollowAndSteady(shape: TerminalCursorShape) throws {
        let harness = try KiteCursorHarness(cursor: TerminalCursorSetting(shape: shape, blinks: true))
        #expect(harness.view.blink.isRunning)
        harness.window.makeFirstResponder(nil)
        #expect(harness.drawn?.isHollow == true)
        #expect(!harness.view.blink.isRunning)
        #expect(harness.view.blinkTimer == nil)
        harness.window.makeFirstResponder(harness.view)
        #expect(harness.drawn?.isHollow == false)
        #expect(harness.view.blink.isRunning)
    }

    @Test(arguments: [TerminalCursorShape.block, .bar, .underline])
    func aWindowThatIsNotKeyMakesItHollowAndSteady(shape: TerminalCursorShape) throws {
        let harness = try KiteCursorHarness(cursor: TerminalCursorSetting(shape: shape, blinks: true))
        harness.window.setKey(false)
        #expect(harness.drawn?.isHollow == true)
        #expect(!harness.view.blink.isRunning)
        harness.window.setKey(true)
        #expect(harness.drawn?.isHollow == false)
        #expect(harness.view.blink.isRunning)
    }

    /// The hollow cursor is an outline of the cell for every shape (the renderer's own drawing).
    @Test(arguments: [ScreenCursorShape.block, .bar, .underline])
    func theHollowCursorIsAnOutline(shape: ScreenCursorShape) throws {
        let renderer = try RenderTestSupport.renderer(scale: 2, variant: .dark)
        let engine = TerminalEngine(columns: 3, rows: 1)
        let frame = engine.takeFrame()
        let state = TerminalCursorDrawState(position: frame.cursor, shape: shape, isHollow: true)
        let canvas = try RenderTestSupport.draw(frame.renderRows, columns: 3, renderer: renderer, cursor: state)
        let drawn = KiteCursorProbe.shape(in: canvas, cell: renderer.cellRect(row: 0, column: 0)) {
            $0 == renderer.colors.cursor
        }
        #expect(drawn == .hollow)
    }
}
