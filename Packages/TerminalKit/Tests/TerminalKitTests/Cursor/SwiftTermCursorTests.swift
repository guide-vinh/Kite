import AppKit
import CoreKit
import SwiftTerm
@testable import TerminalKit
import Testing

/// Engine: SwiftTerm. The cursor the user chose (brief 50 W3, FR-TERM-31/32), probed in the caret layer SwiftTerm
/// actually draws (`SwiftTermCaretProbe`), in a real window as first responder.
@MainActor
struct SwiftTermCursorTests {
    private static let bar = TerminalCursorSetting(shape: .bar, blinks: true)
    private static let underline = TerminalCursorSetting(shape: .underline, blinks: true)
    private static let steadyBlockSequence = "\u{1B}[2 q"
    private static let resetStyleSequence = "\u{1B}[0 q"
    private static let fullResetSequence = "\u{1B}c"

    /// Item 1 (the check): a focused view at an idle prompt shows a solid, blinking block with the defaults.
    @Test func focusedPromptShowsASolidBlinkingBlock() async throws {
        let harness = try await SwiftTermCursorHarness.make()
        #expect(SwiftTermCaretProbe.isShown(in: harness.view))
        #expect(harness.drawn == .block)
        #expect(harness.isBlinking)
        #expect(harness.view.getTerminal().options.cursorStyle == .blinkBlock)
    }

    @Test(arguments: [
        (TerminalCursorShape.block, DrawnCursorShape.block),
        (.bar, .bar),
        (.underline, .underline),
    ])
    func eachShapeIsDrawn(shape: TerminalCursorShape, drawn: DrawnCursorShape) async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: TerminalCursorSetting(shape: shape, blinks: false))
        #expect(harness.drawn == drawn)
        #expect(!harness.isBlinking)
    }

    @Test func aSettingChangeReachesTheOpenView() async throws {
        let harness = try await SwiftTermCursorHarness.make()
        harness.session.apply(cursor: TerminalCursorSetting(shape: .underline, blinks: false))
        #expect(harness.drawn == .underline)
        #expect(!harness.isBlinking)
        harness.session.apply(cursor: Self.bar)
        #expect(harness.drawn == .bar)
        #expect(harness.isBlinking)
    }

    @Test func aProgramsStyleWinsUntilItResetsToTheSetting() async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: Self.bar)
        try await harness.output(Self.steadyBlockSequence)
        #expect(harness.drawn == .block)
        #expect(!harness.isBlinking)
        harness.session.apply(cursor: Self.underline)
        #expect(harness.drawn == .block, "the program's style stays over a setting change")
        try await harness.output(Self.resetStyleSequence)
        #expect(harness.drawn == .underline, "DECSCUSR 0 returns to the setting, not SwiftTerm's block")
        #expect(harness.isBlinking)
    }

    @Test func aResetSplitOverTwoChunksIsFound() async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: Self.bar)
        try await harness.output(Self.steadyBlockSequence)
        try await harness.output("\u{1B}[0")
        try await harness.output(" q")
        #expect(harness.drawn == .bar)
    }

    @Test func aFullResetReturnsToTheSetting() async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: Self.underline)
        try await harness.output(Self.steadyBlockSequence)
        try await harness.output(Self.fullResetSequence + SwiftTermCursorHarness.prompt)
        #expect(harness.drawn == .underline)
    }

    @Test func reduceMotionStopsTheBlinkOfTheSettingAndOfAProgram() async throws {
        let harness = try await SwiftTermCursorHarness.make(reduceMotion: true)
        #expect(harness.drawn == .block)
        #expect(!harness.isBlinking)
        try await harness.output("\u{1B}[5 q") // a blinking bar
        #expect(harness.drawn == .bar)
        #expect(!harness.isBlinking)
        harness.setReduceMotion(false)
        #expect(harness.isBlinking, "the program's blinking bar blinks once Reduce Motion is off")
        harness.setReduceMotion(true)
        #expect(!harness.isBlinking)
    }

    @Test(arguments: [TerminalCursorShape.block, .bar, .underline])
    func anotherFirstResponderMakesItHollowAndSteady(shape: TerminalCursorShape) async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: TerminalCursorSetting(shape: shape, blinks: true))
        harness.window.makeFirstResponder(nil)
        #expect(harness.drawn == .hollow)
        #expect(!harness.isBlinking)
        harness.window.makeFirstResponder(harness.view)
        #expect(harness.drawn != .hollow)
        #expect(harness.isBlinking)
    }

    @Test(arguments: [TerminalCursorShape.block, .bar, .underline])
    func aWindowThatIsNotKeyMakesItHollowAndSteady(shape: TerminalCursorShape) async throws {
        let harness = try await SwiftTermCursorHarness.make(cursor: TerminalCursorSetting(shape: shape, blinks: true))
        harness.window.setKey(false)
        #expect(harness.drawn == .hollow)
        #expect(!harness.isBlinking)
        harness.window.setKey(true)
        #expect(harness.drawn != .hollow)
        #expect(harness.isBlinking)
    }
}
