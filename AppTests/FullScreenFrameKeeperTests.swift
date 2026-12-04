import AppKit
@testable import Kite
import Testing

/// Live check N (hosted run 47397990396): after full screen a project window came back at the scene's default width.
/// The keeper sets the frame from before full screen again, and leaves a window alone that came back right.
@MainActor
struct FullScreenFrameKeeperTests {
    private static let before = NSRect(x: 40, y: 60, width: 640, height: 480)
    private static let wrong = NSRect(x: 40, y: 60, width: 1100, height: 480)

    private func window() throws -> NSWindow {
        let window = NSWindow(
            contentRect: Self.before, styleMask: [.titled, .resizable], backing: .buffered, defer: true
        )
        window.isReleasedWhenClosed = false
        window.setFrame(Self.before, display: false)
        try #require(window.screen != nil, "the test window lies on a screen")
        return window
    }

    @Test func aWrongFrameAfterFullScreenIsPutBack() throws {
        let window = try window()
        let keeper = FullScreenFrameKeeper()
        keeper.observe(window)
        NotificationCenter.default.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        window.setFrame(Self.wrong, display: false)
        NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(window.frame == Self.before)
        keeper.stop()
    }

    @Test func aLaterResizeOnTheNextTurnIsPutBackToo() async throws {
        let window = try window()
        let keeper = FullScreenFrameKeeper()
        keeper.observe(window)
        keeper.willEnter()
        keeper.didExit()
        window.setFrame(Self.wrong, display: false) // SwiftUI's update after the exit, in the same turn
        #expect(await Poll.until { window.frame == Self.before })
        keeper.stop()
    }

    @Test func nothingHappensOutsideFullScreen() throws {
        let window = try window()
        let keeper = FullScreenFrameKeeper()
        keeper.observe(window)
        window.setFrame(Self.wrong, display: false)
        NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(window.frame == Self.wrong, "no full screen started: a user's resize stays")
        keeper.stop()
        NotificationCenter.default.post(name: NSWindow.willEnterFullScreenNotification, object: window)
        window.setFrame(Self.before, display: false)
        NotificationCenter.default.post(name: NSWindow.didExitFullScreenNotification, object: window)
        #expect(window.frame == Self.before, "stopped: nothing observed")
    }
}
