import AppKit

/// FSBAND: the project window's toolbar hides with the menu bar in full screen.
///
/// The workspace keeps an empty `.unifiedCompact` toolbar only to place the traffic lights; its 40 pt row is the
/// content's top row (editor tab strip, maximized terminal header, panel header with its window-drag shields). In full
/// screen AppKit shows a visible toolbar for good in its own full-screen title-bar window above the content and draws
/// the title-bar background there (opaque, `titlebarAppearsTransparent` does not reach it): a white band over that top
/// row, which hid the tab strips and took their clicks (live check N, IDLE-20261204-2235). With `.autoHideToolbar`
/// the toolbar slides in only with the menu bar, when the pointer reaches the top edge, as in other apps' full screen.
extension WindowCloseGuard {
    func window(
        _ window: NSWindow,
        willUseFullScreenPresentationOptions proposedOptions: NSApplication.PresentationOptions = []
    ) -> NSApplication.PresentationOptions {
        let options = forwardedFullScreenOptions(window, proposedOptions) ?? proposedOptions
        return Self.fullScreenOptions(from: options)
    }

    /// The options with the toolbar hiding along with the menu bar. AppKit accepts `.autoHideToolbar` only together
    /// with `.fullScreen` and `.autoHideMenuBar` (what full screen proposes); any other proposal is kept as it is.
    nonisolated static func fullScreenOptions(
        from proposed: NSApplication.PresentationOptions
    ) -> NSApplication.PresentationOptions {
        guard proposed.isSuperset(of: [.fullScreen, .autoHideMenuBar]) else {
            return proposed
        }
        return proposed.union(.autoHideToolbar)
    }
}
