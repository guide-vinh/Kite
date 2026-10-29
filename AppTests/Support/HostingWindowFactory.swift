import AppKit
import SwiftUI

/// A titled, unified-toolbar window hosting SwiftUI content the way the app's `Window` scene does, with the SwiftUI
/// toolbar and title bridged into the window (`sceneBridgingOptions`).
@MainActor
enum HostingWindowFactory {
    static func makeWindow(
        with content: some View,
        size: NSSize,
        appearance: NSAppearance.Name? = nil,
        appearsKey: Bool = false
    ) -> NSWindow {
        let windowClass: NSWindow.Type = appearsKey ? KeyAppearanceWindow.self : NSWindow.self
        let window = windowClass.init(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .unified
        window.appearance = appearance.flatMap(NSAppearance.init(named:)) // Before the content, so it renders in it.
        let controller = NSHostingController(rootView: content)
        controller.sceneBridgingOptions = [.toolbars, .title]
        controller.sizingOptions = [] // Keep the given window size instead of the content's ideal size.
        controller.view.frame = NSRect(origin: .zero, size: size) // The window adopts this size.
        window.contentViewController = controller
        window.setContentSize(size)
        window.layoutIfNeeded()
        return window
    }
}
