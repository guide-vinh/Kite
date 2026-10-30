import SwiftUI

/// Sizes of the editor pane in the main area (header, dirty dot, Get Info popover) and its defaults.
extension Layout {
    /// Editor font size used when nothing is stored for the editor or the terminal (equals
    /// `terminalDefaultFontSize`, so the two code fonts start out alike); View > Actual Size returns to it.
    static let editorDefaultFontSize: Double = 12.5
    /// Columns per tab stop when Settings hold no value (`AppSettings.editorTabWidth`).
    static let editorDefaultTabWidth = 4
    /// Height of the slim header above the editor (icon, file name, dirty dot, notice, Info button).
    static let editorHeaderHeight: CGFloat = 30
    /// Diameter of the unsaved-changes dot after the file name.
    static let editorDirtyDotSize: CGFloat = 7
    /// Width of the Get Info popover opened from the editor header.
    static let editorInfoPopoverWidth: CGFloat = 420
    /// Padding around the Get Info block inside that popover.
    static let editorInfoPopoverPadding: CGFloat = 16

    // MARK: Editor tab strip (styled like the terminal strip)

    /// Height of the editor tab strip: the terminal strip's.
    static let editorTabBarHeight: CGFloat = terminalTabBarHeight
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
