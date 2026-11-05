import AppKit
import TerminalCore
@testable import TerminalKit
import Testing

/// Focus reports (TE-IN-13) driven by the real window key notifications (brief T14): the view's observer
/// (`viewWillMove(toWindow:)` in `+Cursor`) receives `NSWindow.didBecomeKeyNotification` / `didResignKeyNotification`
/// posted on `NotificationCenter.default` for ITS window only, and stops receiving the old window's once it moves.
/// A test host cannot make a window key, so the `isWindowKey` seam answers what the notification announces; the
/// notification itself is the only trigger (no direct `updateWindowKeyState()` call).
@MainActor
struct GridFocusNotificationTests {
    private static let focusIn: [UInt8] = [0x1B, 0x5B, 0x49]
    private static let focusOut: [UInt8] = [0x1B, 0x5B, 0x4F]

    /// A harness with mode 1004 set, the view first responder and the seam answering "not key".
    private static func harness() throws -> (GridInputHarness, WindowKeySetting) {
        let harness = try GridInputHarness()
        let setting = WindowKeySetting()
        harness.view.isWindowKey = { _ in setting.isKey }
        harness.feed("\u{1B}[?1004h")
        harness.clearBytes()
        return (harness, setting)
    }

    private static func post(_ name: Notification.Name, for window: NSWindow) {
        NotificationCenter.default.post(name: name, object: window)
    }

    private static func otherWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: GridInputHarness.frame, styleMask: [.titled], backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        return window
    }

    @Test func keyNotificationsSendFocusInThenOut() throws {
        let (harness, setting) = try Self.harness()
        setting.isKey = true
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn)
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn, "a repeated gain sends nothing")
        setting.isKey = false
        Self.post(NSWindow.didResignKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn + Self.focusOut)
        Self.post(NSWindow.didResignKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn + Self.focusOut, "a repeated loss sends nothing")
    }

    @Test func anotherWindowsNotificationsChangeNothing() throws {
        let (harness, setting) = try Self.harness()
        let other = Self.otherWindow()
        setting.isKey = true
        Self.post(NSWindow.didBecomeKeyNotification, for: other)
        #expect(harness.bytes.isEmpty)
        #expect(!harness.view.blink.isWindowKey, "the cursor state did not follow another window")
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn)
        setting.isKey = false
        Self.post(NSWindow.didResignKeyNotification, for: other)
        #expect(harness.bytes == Self.focusIn)
        #expect(harness.view.blink.isWindowKey)
    }

    /// After leaving the window the old window's notifications reach nothing: no bytes, and the key state the cursor
    /// is drawn with stays what it was when the view left.
    @Test func oldWindowsNotificationsAreIgnoredAfterLeaving() throws {
        let (harness, setting) = try Self.harness()
        setting.isKey = true
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn)
        harness.window.contentView = nil
        let afterLeaving = harness.bytes
        let keyAfterLeaving = harness.view.blink.isWindowKey
        setting.isKey = !keyAfterLeaving
        Self.post(NSWindow.didResignKeyNotification, for: harness.window)
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes == afterLeaving)
        #expect(harness.view.blink.isWindowKey == keyAfterLeaving)
    }

    @Test func secondWindowDrivesTheViewAndTheFirstNoLonger() throws {
        let (harness, setting) = try Self.harness()
        let second = Self.otherWindow()
        defer { second.orderOut(nil) }
        harness.window.contentView = nil
        second.contentView = harness.view
        second.makeFirstResponder(harness.view)
        harness.clearBytes()
        setting.isKey = true
        Self.post(NSWindow.didBecomeKeyNotification, for: harness.window)
        #expect(harness.bytes.isEmpty, "the first window no longer drives the view")
        Self.post(NSWindow.didBecomeKeyNotification, for: second)
        #expect(harness.bytes == Self.focusIn)
        setting.isKey = false
        Self.post(NSWindow.didResignKeyNotification, for: harness.window)
        #expect(harness.bytes == Self.focusIn, "the first window no longer drives the view")
        Self.post(NSWindow.didResignKeyNotification, for: second)
        #expect(harness.bytes == Self.focusIn + Self.focusOut)
    }
}
