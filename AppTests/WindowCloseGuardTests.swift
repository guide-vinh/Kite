import AppKit
@testable import Kite
import Testing

/// The window delegate proxy that asks before a project window with unsaved changes closes, the close button's dot,
/// and the quit question.
@MainActor
struct WindowCloseGuardTests {
    /// Stands in for SwiftUI's window delegate: records what reaches it.
    private final class RecordingDelegate: NSObject, NSWindowDelegate {
        var shouldCloseCalls = 0
        var resizeCalls = 0
        var keyCalls = 0
        var allowsClose = true

        func windowShouldClose(_: NSWindow) -> Bool {
            shouldCloseCalls += 1
            return allowsClose
        }

        func windowDidResize(_: Notification) {
            resizeCalls += 1
        }

        func windowDidBecomeKey(_: Notification) {
            keyCalls += 1
        }
    }

    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
            styleMask: [.titled, .closable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        return window
    }

    @Test func refusesToCloseWhileShouldCloseSaysNo() throws {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)
        let asked = CallRecorder<Void>()
        closeGuard.shouldClose = {
            asked.record(())
            return false
        }

        let delegate = try #require(window.delegate)
        #expect(delegate.windowShouldClose?(window) == false)
        #expect(asked.count == 1)
        #expect(original.shouldCloseCalls == 0, "the original delegate is not asked when the guard refuses")

        closeGuard.shouldClose = { true }
        #expect(delegate.windowShouldClose?(window) == true)
        #expect(original.shouldCloseCalls == 1)
        original.allowsClose = false
        #expect(delegate.windowShouldClose?(window) == false, "the original delegate still decides")
    }

    @Test func forwardsEveryOtherDelegateMessageToTheOriginal() throws {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)
        #expect(window.delegate === closeGuard)

        let delegate = try #require(window.delegate)
        #expect(delegate.responds(to: #selector(NSWindowDelegate.windowDidResize(_:))))
        #expect(!delegate.responds(to: #selector(NSWindowDelegate.windowDidMove(_:))))
        delegate.windowDidResize?(Notification(name: NSWindow.didResizeNotification, object: window))
        delegate.windowDidBecomeKey?(Notification(name: NSWindow.didBecomeKeyNotification, object: window))
        window.setContentSize(NSSize(width: 320, height: 220)) // A real resize, sent by AppKit.
        #expect(original.resizeCalls == 2)
        #expect(original.keyCalls == 1)
    }

    /// AUDITBASIC crash: the window registered the guard for `windowDidResize:` while SwiftUI's delegate was alive;
    /// after that delegate is released, a resize must not send an unrecognized selector (SIGABRT before the fix).
    @Test func resizeAfterTheOriginalDelegateIsGoneDoesNotCrash() throws {
        let window = makeWindow()
        let closeGuard = WindowCloseGuard()
        weak var released: RecordingDelegate?
        autoreleasepool {
            let original = RecordingDelegate()
            released = original
            window.delegate = original
            closeGuard.install(on: window)
            window.setContentSize(NSSize(width: 320, height: 220))
            #expect(original.resizeCalls == 1)
        }
        try #require(released == nil, "SwiftUI's delegate is gone, as when the project closes")
        #expect(window.delegate === closeGuard)
        window.setContentSize(NSSize(width: 340, height: 240)) // Posts windowDidResize: to the guard.
        NotificationCenter.default.post(name: NSWindow.didBecomeKeyNotification, object: window)
        #expect(window.frame.width >= 340)
    }

    @Test func uninstallRestoresTheOriginalDelegate() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)
        #expect(closeGuard.isInstalled)
        closeGuard.uninstall()
        #expect(window.delegate === original)
        #expect(!closeGuard.isInstalled)
    }

    @Test func closeWithoutAskingSkipsTheGuardOnce() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)
        closeGuard.shouldClose = { false }
        window.makeKeyAndOrderFront(nil)

        window.performClose(nil)
        #expect(window.isVisible, "the guard kept the window open")

        closeGuard.closeWithoutAsking()
        #expect(!window.isVisible)
        #expect(original.shouldCloseCalls == 1)
    }

    @Test func observerViewInstallsTheGuardAndMirrorsDocumentEdited() {
        let window = makeWindow()
        let original = RecordingDelegate()
        window.delegate = original
        let observer = ProjectWindowObserverView()
        window.contentView?.addSubview(observer)
        #expect(observer.closeGuard.isInstalled)
        #expect(!window.isDocumentEdited)

        observer.isDocumentEdited = true
        #expect(window.isDocumentEdited)
        observer.isDocumentEdited = false
        #expect(!window.isDocumentEdited)

        observer.removeFromSuperview()
        #expect(window.delegate === original)
    }

    @Test func observerViewReinstallsTheGuardWhenTheDelegateIsReplaced() {
        let window = makeWindow()
        let observer = ProjectWindowObserverView()
        window.contentView?.addSubview(observer)
        let replacement = RecordingDelegate()
        window.delegate = replacement
        observer.ensureCloseGuard()
        #expect(window.delegate === observer.closeGuard)
        observer.removeFromSuperview()
        #expect(window.delegate === replacement)
    }
}
