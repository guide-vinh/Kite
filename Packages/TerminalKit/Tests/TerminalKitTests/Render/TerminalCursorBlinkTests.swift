import AppKit
@testable import TerminalKit
import Testing

/// The cursor blink state machine and the view's Reduce Motion wiring (TE-REN-09).
@MainActor
struct TerminalCursorBlinkTests {
    private static func running() -> TerminalCursorBlink {
        var blink = TerminalCursorBlink()
        blink.isStyleBlinking = true
        blink.isWindowKey = true
        return blink
    }

    @Test func blinksOnOffWhileRunning() {
        var blink = Self.running()
        #expect(blink.isRunning)
        var drawn: [Bool] = [blink.isCursorDrawn]
        for _ in 0 ..< 4 {
            let changed1 = blink.tick()
            #expect(changed1)
            drawn.append(blink.isCursorDrawn)
        }
        #expect(drawn == [true, false, true, false, true])
    }

    @Test func outputResetsToOn() {
        var blink = Self.running()
        _ = blink.tick()
        #expect(!blink.isCursorDrawn)
        let changed2 = blink.resetOnOutput()
        #expect(changed2)
        #expect(blink.isCursorDrawn)
        let changed3 = blink.resetOnOutput()
        #expect(!changed3)
    }

    @Test func reduceMotionKeepsTheCursorSteady() {
        var blink = Self.running()
        blink.isReduceMotionOn = true
        #expect(!blink.isRunning)
        let changed4 = blink.tick()
        #expect(!changed4)
        #expect(blink.isCursorDrawn)
    }

    @Test func stopsWhenTheWindowIsNotKey() {
        var blink = Self.running()
        _ = blink.tick()
        blink.isWindowKey = false
        #expect(!blink.isRunning)
        #expect(blink.isCursorDrawn)
        let changed5 = blink.tick()
        #expect(!changed5)
    }

    @Test func steadyStyleAndHiddenCursorDoNotBlink() {
        var steady = Self.running()
        steady.isStyleBlinking = false
        #expect(!steady.isRunning)
        var hidden = Self.running()
        hidden.isCursorVisible = false
        #expect(!hidden.isRunning)
        #expect(!hidden.isCursorDrawn)
    }

    @Test func viewRereadsReduceMotionOnTheWorkspaceNotification() throws {
        let center = NotificationCenter()
        let setting = ReduceMotionSetting()
        let view = try TerminalGridView(
            engine: TerminalEngine(columns: 10, rows: 3),
            fontName: TerminalTestSupport.missingFontName,
            fontSize: RenderTestSupport.fontSize,
            theme: KiteSkyTheme.theme(.light),
            logger: TerminalTestSupport.logger,
            reduceMotion: { setting.isOn },
            workspaceNotifications: center
        )
        ScrollerStylePin.pin(view)
        #expect(!view.blink.isReduceMotionOn)
        // Stand-in for a key window (tests never make a real window key).
        view.blink.isWindowKey = true
        view.restartBlinkTimer()
        #expect(view.blinkTimer != nil)
        setting.isOn = true
        center.post(name: NSWorkspace.accessibilityDisplayOptionsDidChangeNotification, object: nil)
        #expect(view.blink.isReduceMotionOn)
        #expect(view.blinkTimer == nil)
    }
}
