import SwiftUI

/// Sizes of the editor pane in the main area (header, dirty dot, Get Info popover) and its defaults.
extension Layout {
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
}
