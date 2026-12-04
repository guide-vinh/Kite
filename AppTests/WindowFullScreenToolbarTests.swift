import AppKit
@testable import Kite
import Testing

/// FSBAND: in full screen the project window's toolbar hides with the menu bar, so the content's top row (editor tab
/// strip, maximized terminal header, panel header) is not covered by the full-screen title-bar band.
@MainActor
struct WindowFullScreenToolbarTests {
    /// What AppKit proposes when a window enters full screen.
    private static let fullScreenProposal: NSApplication.PresentationOptions = [
        .fullScreen, .autoHideMenuBar, .autoHideDock,
    ]

    /// Stands in for SwiftUI's window delegate, choosing its own full-screen options.
    private final class ChoosingDelegate: NSObject, NSWindowDelegate {
        var calls = 0
        let added: NSApplication.PresentationOptions

        init(adding added: NSApplication.PresentationOptions) {
            self.added = added
        }

        func window(
            _: NSWindow,
            willUseFullScreenPresentationOptions proposedOptions: NSApplication.PresentationOptions = []
        ) -> NSApplication.PresentationOptions {
            calls += 1
            return proposedOptions.union(added)
        }
    }

    /// A workspace-like window: full-size content under an empty compact toolbar (`WindowChromeView`).
    private func makeWindow() -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 200),
            styleMask: [.titled, .closable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.toolbar = NSToolbar()
        window.toolbarStyle = .unifiedCompact
        return window
    }

    @Test func fullScreenHidesTheToolbarWithTheMenuBar() throws {
        let window = makeWindow()
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)

        let delegate = try #require(window.delegate)
        let selector = #selector(NSWindowDelegate.window(_:willUseFullScreenPresentationOptions:))
        #expect(delegate.responds(to: selector), "AppKit asks the delegate only when it answers")
        let options = try #require(
            delegate.window?(window, willUseFullScreenPresentationOptions: Self.fullScreenProposal)
        )
        #expect(options.contains(.autoHideToolbar))
        #expect(options.isSuperset(of: Self.fullScreenProposal), "the proposal is kept")
    }

    @Test func keepsWhatTheOriginalDelegateChose() throws {
        let window = makeWindow()
        let original = ChoosingDelegate(adding: .disableAppleMenu)
        window.delegate = original
        let closeGuard = WindowCloseGuard()
        closeGuard.install(on: window)

        let delegate = try #require(window.delegate)
        let options = try #require(
            delegate.window?(window, willUseFullScreenPresentationOptions: Self.fullScreenProposal)
        )
        #expect(original.calls == 1)
        #expect(options.contains(.disableAppleMenu))
        #expect(options.contains(.autoHideToolbar))
    }

    @Test(arguments: [
        NSApplication.PresentationOptions([.fullScreen, .hideMenuBar, .hideDock]),
        NSApplication.PresentationOptions([.autoHideMenuBar]),
        NSApplication.PresentationOptions([]),
    ])
    func leavesOtherProposalsAlone(proposed: NSApplication.PresentationOptions) {
        // AppKit refuses `.autoHideToolbar` without both `.fullScreen` and `.autoHideMenuBar`.
        #expect(WindowCloseGuard.fullScreenOptions(from: proposed) == proposed)
    }
}
