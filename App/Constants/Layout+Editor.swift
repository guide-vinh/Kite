import SwiftUI

/// Sizes of the editor pane in the main area (dirty dot, Get Info popover, tab strip) and its defaults.
extension Layout {
    /// Editor font size used when nothing is stored for the editor or the terminal (equals
    /// `terminalDefaultFontSize`, so the two code fonts start out alike); View > Actual Size returns to it.
    static let editorDefaultFontSize: Double = 12.5
    /// Columns per tab stop when Settings hold no value (`AppSettings.editorTabWidth`).
    static let editorDefaultTabWidth = 4
    /// Diameter of the unsaved-changes dot in an editor tab.
    static let editorDirtyDotSize: ScalableLength = 7
    /// Width of the Get Info popover opened from the Info button at the editor strip's trailing end.
    static let editorInfoPopoverWidth: ScalableLength = 420
    /// Padding around the Get Info block inside that popover.
    static let editorInfoPopoverPadding: ScalableLength = 16
    /// Gap between the Info button and its Get Info card, and the card's least distance from the window's side edges
    /// (`ClickPanelPresenter`, UX1-11).
    static let editorInfoPanelGap: ScalableLength = 6

    // MARK: Editor tab strip (styled like the terminal strip)

    // The band's chip metrics are in `Layout+Chips.swift` (Floating Glass spec §2 "Tabs").

    /// Narrowest an editor tab chip may become, wide enough that a name like `Sample1.swift`, selected, shows whole at
    /// Medium (decision 2026-11-09, up from 130: padding 10 + glyph 18 + three gaps of 7 + title 84 + control 14 +
    /// padding 8); with more tabs than fit, the band scrolls.
    static let editorTabMinWidth: ScalableLength = 155
    /// Widest an editor tab chip may become (chips are content-sized and left-aligned up to this).
    static let editorTabMaxWidth: ScalableLength = 220
    /// The square that holds a tab's close button or its unsaved-changes dot (the title does not move between them).
    static let editorTabTrailingControlSize: ScalableLength = 14
    /// The editor strip has no New Tab button: no width is kept for one (`TerminalTabStripLayout`).
    static let editorTabStripNewTabWidth: CGFloat = 0
}
