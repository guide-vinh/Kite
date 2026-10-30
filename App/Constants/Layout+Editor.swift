import SwiftUI

/// Sizes of the editor pane in the main area (dirty dot, Get Info popover, tab strip) and its defaults.
extension Layout {
    /// Editor font size used when nothing is stored for the editor or the terminal (equals
    /// `terminalDefaultFontSize`, so the two code fonts start out alike); View > Actual Size returns to it.
    static let editorDefaultFontSize: Double = 12.5
    /// Columns per tab stop when Settings hold no value (`AppSettings.editorTabWidth`).
    static let editorDefaultTabWidth = 4
    /// Diameter of the unsaved-changes dot in an editor tab.
    static let editorDirtyDotSize: CGFloat = 7
    /// Width of the Get Info popover opened from the Info button at the editor strip's trailing end.
    static let editorInfoPopoverWidth: CGFloat = 420
    /// Padding around the Get Info block inside that popover.
    static let editorInfoPopoverPadding: CGFloat = 16

    // MARK: Editor tab strip (styled like the terminal strip)

    // The strip shares the terminal strip's tokens below; only its height differs: it is the main column's top row,
    // as high as the window's traffic-light row (`TitlebarGeometry.rowHeight`, `Layout.titlebarRowHeight` until the
    // window reports its own), not `terminalTabBarHeight`.

    /// Narrowest an editor tab may become; with more tabs than fit, the strip scrolls.
    static let editorTabMinWidth: CGFloat = terminalTabMinWidth
    /// Widest an editor tab may become (tabs are natural-width and left-aligned up to this).
    static let editorTabMaxWidth: CGFloat = terminalTabMaxWidth
    /// Horizontal padding inside an editor tab.
    static let editorTabHorizontalPadding: CGFloat = terminalTabHorizontalPadding
    /// The square that holds a tab's close button or its unsaved-changes dot (the title does not move between them).
    static let editorTabTrailingControlSize: CGFloat = 14
    /// The editor strip has no New Tab button: no width is kept for one (`TerminalTabStripLayout`).
    static let editorTabStripNewTabWidth: CGFloat = 0
}
