import CoreKit
import TerminalCore
@testable import TerminalKit
import Testing

/// The Settings cursor in the engine's terms (`TerminalCursorStyleMapping`).
struct TerminalCursorStyleMappingTests {
    private static let kiteShapes: [ScreenCursorShape] = [.block, .bar, .underline]

    @Test(arguments: TerminalCursorShape.allCases, [true, false])
    func eachSettingMapsToTheEngine(shape: TerminalCursorShape, blinks: Bool) throws {
        let shapeIndex = try #require(TerminalCursorShape.allCases.firstIndex(of: shape))
        let setting = TerminalCursorSetting(shape: shape, blinks: blinks)
        #expect(
            TerminalCursorStyleMapping.screenStyle(setting)
                == ScreenCursorStyle(shape: Self.kiteShapes[shapeIndex], blinking: blinks)
        )
    }

    @Test func theDefaultIsABlinkingBlockAsBefore() {
        #expect(TerminalCursorStyleMapping.screenStyle(.default) == TerminalDefaults.cursorStyle)
    }
}
