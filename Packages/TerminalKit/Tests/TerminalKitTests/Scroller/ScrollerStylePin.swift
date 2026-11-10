import AppKit
@testable import TerminalKit

/// Pins the terminal views' overlay scroller to one scroller style in tests (step 41b), through the scroller's own
/// `preferredStyle` seam, so no test depends on the machine.
///
/// `NSScroller.preferredScrollerStyle` follows System Settings "Show scroll bars": with "Automatically" it reads
/// `.overlay` when the process starts and turns `.legacy` after the main run loop has run for about a second when a
/// mouse is attached (AppKit learns of the pointing devices asynchronously). A `.legacy` scroller is visible whenever
/// there is scrollback, so a layer snapshot (`CALayer.render(in:)`, sublayers included) shows its knob while the
/// renderer's full redraw does not. Every factory that hands a test a real `TerminalGridView` or `KiteTerminalView`
/// pins it before the first frame; tests of the legacy behaviour set the seam again afterwards.
@MainActor
enum ScrollerStylePin {
    /// The style every test view uses unless the test sets another: the style the reference machine reports.
    static let style: NSScroller.Style = .overlay

    static func pin(_ view: TerminalGridView) {
        view.overlayScroller.preferredStyle = { style }
    }

    static func pin(_ view: KiteTerminalView) {
        view.overlayScroller.preferredStyle = { style }
    }

    /// Pins `view` when it is one of the two terminal views (a session's `terminalView`); other views have no
    /// overlay scroller.
    static func pin(_ view: NSView) {
        if let grid = view as? TerminalGridView {
            pin(grid)
        } else if let swiftTerm = view as? KiteTerminalView {
            pin(swiftTerm)
        }
    }
}
