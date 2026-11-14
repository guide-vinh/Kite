import CoreKit
import SwiftTerm
import TerminalCore
@testable import TerminalKit
import Testing

/// The Settings cursor in each engine's terms (`TerminalCursorStyleMapping`).
struct TerminalCursorStyleMappingTests {
    /// SwiftTerm's style per (shape, blinks), in `TerminalCursorShape.allCases` order, blinking first. SwiftTerm's
    /// `CursorStyle` is not `Sendable`, so it cannot be a test argument itself.
    private static var swiftTermStyles: [CursorStyle] {
        [.blinkBlock, .steadyBlock, .blinkBar, .steadyBar, .blinkUnderline, .steadyUnderline]
    }

    private static let kiteShapes: [ScreenCursorShape] = [.block, .bar, .underline]

    @Test(arguments: TerminalCursorShape.allCases, [true, false])
    func eachSettingMapsToBothEngines(shape: TerminalCursorShape, blinks: Bool) throws {
        let shapeIndex = try #require(TerminalCursorShape.allCases.firstIndex(of: shape))
        let swiftTerm = Self.swiftTermStyles[shapeIndex * 2 + (blinks ? 0 : 1)]
        let setting = TerminalCursorSetting(shape: shape, blinks: blinks)
        #expect(TerminalCursorStyleMapping.swiftTermStyle(setting) == swiftTerm)
        #expect(TerminalCursorStyleMapping.screenStyle(setting) == ScreenCursorStyle(
            shape: Self.kiteShapes[shapeIndex], blinking: blinks
        ))
        #expect(TerminalCursorStyleMapping.steady(swiftTerm) == TerminalCursorStyleMapping.swiftTermStyle(
            TerminalCursorSetting(shape: shape, blinks: false)
        ))
    }

    @Test func decscusrNumbersMatchSwiftTermsOwnTable() {
        let styles = (0 ... 7).map(TerminalCursorStyleMapping.swiftTermStyle(decscusr:))
        #expect(styles == [
            nil, .blinkBlock, .steadyBlock, .blinkUnderline, .steadyUnderline, .blinkBar, .steadyBar, nil,
        ])
    }

    @Test func theDefaultIsABlinkingBlockAsBefore() {
        #expect(TerminalCursorStyleMapping.screenStyle(.default) == TerminalDefaults.cursorStyle)
        #expect(TerminalCursorStyleMapping.swiftTermStyle(.default) == .blinkBlock)
    }
}
