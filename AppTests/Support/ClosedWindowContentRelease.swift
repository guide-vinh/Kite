import AppKit

/// Frees a closed test window's SwiftUI graph.
///
/// AppKit keeps a test window that was on screen after it is closed (`ProjectWindowReleaseTests`), and the kept shell
/// holds its content, and with it the whole SwiftUI graph. `make test` hosts every app test in one process, and the
/// graphs of the closed windows of the hosted tests and snapshot fixtures ran AttributeGraph out of its data table
/// ("precondition failure: exhausted data space", AGEXHAUST). Dropping the content after the close frees the graph.
/// Deferred one main-actor turn, so the close itself finishes with its content in place.
@MainActor
enum ClosedWindowContentRelease {
    /// Drops `window`'s content controller and content view once it closes, unless it is on screen again by then.
    static func install(on window: NSWindow) {
        _ = NotificationCenter.default.addObserver(
            forName: NSWindow.willCloseNotification, object: window, queue: .main
        ) { [weak window] _ in
            let closed = window
            Task { @MainActor in
                guard let closed, !closed.isVisible else {
                    return
                }
                autoreleasepool {
                    closed.contentViewController = nil
                    closed.contentView = nil
                }
            }
        }
    }
}
