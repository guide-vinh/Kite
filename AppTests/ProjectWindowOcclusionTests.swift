import AppKit
@testable import Kite
import Testing

/// The project window's on-screen report (the bell's "in view"): given when the callback is set and on every occlusion
/// change. The window is never shown; the value is whatever the window says, so the test counts reports and compares.
@MainActor
struct ProjectWindowOcclusionTests {
    private static let frame = NSRect(x: 0, y: 0, width: 200, height: 100)

    private func makeWindow(with view: NSView) -> NSWindow {
        let window = NSWindow(contentRect: Self.frame, styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView?.addSubview(view)
        return window
    }

    @Test func reportsWhenSetAndOnEachOcclusionChange() {
        let view = ProjectWindowObserverView()
        let window = makeWindow(with: view)
        var reports: [Bool] = []
        view.onOcclusionChange = { reports.append($0) }
        let expected = window.occlusionState.contains(.visible)
        #expect(reports == [expected])

        NotificationCenter.default.post(name: NSWindow.didChangeOcclusionStateNotification, object: window)
        #expect(reports == [expected, expected])
        window.close()
    }

    @Test func aViewOutsideAWindowReportsNothing() {
        let view = ProjectWindowObserverView()
        var reports: [Bool] = []
        view.onOcclusionChange = { reports.append($0) }
        #expect(reports.isEmpty)
    }
}
