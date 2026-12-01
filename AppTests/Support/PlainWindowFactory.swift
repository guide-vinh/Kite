import AppKit

/// A titled window whose content view is a plain `NSView`, for tests that add their own AppKit views to it (an
/// `NSHostingController`'s view does not take AppKit subviews; see `HostedViewSlot`).
@MainActor
enum PlainWindowFactory {
    static func makeWindow(size: NSSize) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.animationBehavior = .none // As `HostingWindowFactory`: no open animation that never ends offscreen.
        window.contentView = NSView(frame: NSRect(origin: .zero, size: size))
        return window
    }
}
