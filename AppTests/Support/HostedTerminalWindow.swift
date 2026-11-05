import AppKit
import SwiftTerm
import Testing

/// A window whose first responder is a real SwiftTerm view; its bytes go to a recorder (no process runs).
@MainActor
struct HostedTerminalWindow {
    let window: NSWindow
    let view: TerminalView
    let delegate = RecordingTerminalDelegate()

    init() {
        view = TerminalView(frame: NSRect(x: 0, y: 0, width: 480, height: 240))
        view.terminalDelegate = delegate
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        #expect(window.makeFirstResponder(view))
    }
}
