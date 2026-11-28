import AppKit
import SwiftUI

/// A titled, unified-toolbar window hosting SwiftUI content the way the app's `Window` scene does, with the SwiftUI
/// toolbar and title bridged into the window (`sceneBridgingOptions`). Closing the window drops its content one
/// main-actor turn later, which frees its SwiftUI graph (`ClosedWindowContentRelease`).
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
        // No open animation: while the display is off it never ends and keeps a dispatch worker forever; 64 of them
        // leave none for the find bar's search, and the next editor close hung the suite (brief 32).
        window.animationBehavior = .none
        window.toolbarStyle = .unified
        window.appearance = appearance.flatMap(NSAppearance.init(named:)) // Before the content, so it renders in it.
        let controller = NSHostingController(rootView: content)
        controller.sceneBridgingOptions = [.toolbars, .title]
        controller.sizingOptions = [] // Keep the given window size instead of the content's ideal size.
        controller.view.frame = NSRect(origin: .zero, size: size) // The window adopts this size.
        window.contentViewController = controller
        window.setContentSize(size)
        window.layoutIfNeeded()
        ClosedWindowContentRelease.install(on: window)
        return window
    }
}
