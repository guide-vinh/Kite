import AppKit
@testable import Kite
import Testing

/// UX1-04: a cross-window project switch moves the target window onto the source's frame only when they differ, and
/// never with a synchronous draw (`display: false`).
@MainActor
struct ProjectWindowFrameMatchTests {
    private static let source = URL(filePath: "/projects/source", directoryHint: .isDirectory)
    private static let target = URL(filePath: "/projects/target", directoryHint: .isDirectory)
    /// Off the main screen where the test host's window placer puts shown windows (TESTHOSTSCREEN), so it never moves
    /// the target the switcher orders in.
    private static let sourceFrame = offMainScreen(NSRect(x: 120, y: 140, width: 640, height: 480))
    private static let otherFrame = offMainScreen(NSRect(x: 40, y: 60, width: 500, height: 360))

    private static func offMainScreen(_ frame: NSRect) -> NSRect {
        let screens = NSScreen.screens.map {
            TestHostScreenPolicy.Screen(frame: $0.frame, visibleFrame: $0.visibleFrame)
        }
        let forced = ProcessInfo.processInfo.environment[TestHostScreenPolicy.environmentVariable]
            == TestHostScreenPolicy.offScreenValue
        return TestHostScreenPolicy.targetFrame(for: frame, screens: screens, forceOffScreen: forced)
    }

    @Test func equalFramesAreNotSetAgain() {
        let source = FrameRecordingWindow(frame: Self.sourceFrame)
        let target = FrameRecordingWindow(frame: Self.sourceFrame)
        AppKitProjectWindowSwitcher.matchFrame(of: target, to: source)
        #expect(target.frameCalls.isEmpty)
    }

    @Test func aDifferentFrameIsSetWithoutADraw() {
        let source = FrameRecordingWindow(frame: Self.sourceFrame)
        let target = FrameRecordingWindow(frame: Self.otherFrame)
        AppKitProjectWindowSwitcher.matchFrame(of: target, to: source)
        #expect(target.frameCalls == [.init(frame: source.frame, display: false)])
        #expect(target.frame == source.frame)
    }

    /// Through the switcher: the first bring-forward sets the source's frame without a draw, the second (frames now
    /// equal) sets nothing.
    @Test func bringForwardSetsTheFrameOnceThenNotAgain() {
        let switcher = AppKitProjectWindowSwitcher()
        let source = FrameRecordingWindow(frame: Self.sourceFrame)
        let target = FrameRecordingWindow(frame: Self.otherFrame)
        defer {
            source.close()
            target.close()
        }
        switcher.register(source, for: Self.source)
        switcher.register(target, for: Self.target)
        switcher.bringForward(Self.target, matchingFrameOf: Self.source)
        #expect(target.frameCalls.first == .init(frame: source.frame, display: false))
        #expect(target.frameCalls.allSatisfy { !$0.display }, "no synchronous draw")
        let count = target.frameCalls.count
        switcher.bringForward(Self.target, matchingFrameOf: Self.source)
        #expect(target.frameCalls.count == count, "equal frames: no second setFrame")
    }
}
