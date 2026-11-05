import CoreGraphics

/// Sizes of the Floating Glass Settings window (`docs/design/floating-glass/spec.md` §2, §9; handoff item 12): the tab
/// chips on the shell, the floating body with its grouped boxes, the theme swatches, the segmented controls and
/// switches, and the terminal preview.
extension Layout {
    // MARK: Window

    /// The Settings window's fixed width.
    static let settingsWindowWidth: CGFloat = 680
    /// The Settings window's fixed height (Fable's piece D review: 560, up from the spec's 520; the Terminal and
    /// Keymap panes may still scroll).
    static let settingsWindowHeight: CGFloat = 560

    // MARK: Tab chips (in the 52 pt title area, on the shell)

    /// Height of the title area that holds the tab chips (beside the traffic lights).
    static let settingsTabBarHeight: CGFloat = 52
    /// Width of one tab chip (glyph over label).
    static let settingsTabWidth: CGFloat = 76
    /// Height of one tab chip.
    static let settingsTabHeight: CGFloat = 44
    /// Height of the box a tab's glyph is centred in (glyphs differ in height; the labels stay on one line).
    static let settingsTabGlyphBoxHeight: CGFloat = 22
    /// Space between a tab's glyph and its label.
    static let settingsTabInnerSpacing: CGFloat = 2
    /// Space between two tab chips.
    static let settingsTabSpacing: CGFloat = 4

    // MARK: Body (one floating panel)

    /// Horizontal padding inside the body panel.
    static let settingsBodyHorizontalPadding: CGFloat = 20
    /// Vertical padding inside the body panel.
    static let settingsBodyVerticalPadding: CGFloat = 18
    /// Vertical gap between two groups.
    static let settingsSectionSpacing: CGFloat = 20
    /// Gap between a group's title and its box.
    static let settingsGroupTitleGap: CGFloat = 8
    /// Gap between a group's box and its footnote.
    static let settingsGroupFooterGap: CGFloat = 6
    /// Side inset of a group's title and footnote (lined up with the rows' text).
    static let settingsGroupTitleInset: CGFloat = 2

    // MARK: Keymap table

    /// Height of the Keymap tab's scrolling shortcut table (about 14 rows).
    static let keymapTableHeight: CGFloat = 392
    /// Minimum height of one row of the shortcut table.
    static let keymapRowHeight: CGFloat = 28
    /// Minimum width of the shortcut column (the longest key text, e.g. "⌃⇧⇥", right-aligned).
    static let keymapShortcutColumnWidth: CGFloat = 72

    // MARK: Rows

    /// A row with one line (title and control).
    static let settingsRowHeight: CGFloat = 40
    /// A row with a title and a hint (spec §2: 48 pt).
    static let settingsSwitchRowHeight: CGFloat = 48
    /// Horizontal padding inside a row.
    static let settingsRowHorizontalPadding: CGFloat = 12
    /// Vertical padding inside a row whose hint wraps.
    static let settingsRowVerticalPadding: CGFloat = 7
    /// Least space between a row's text and its control.
    static let settingsRowControlGap: CGFloat = 16
    /// Space between a row's title and its hint.
    static let settingsSwitchRowTextSpacing: CGFloat = 2
    /// Space between a value and its stepper.
    static let settingsStepperGap: CGFloat = 8

    // MARK: Segmented control

    /// Height of a segmented control's track.
    static let segmentedTrackHeight: CGFloat = 26
    /// Inset of the selected item's chip inside the track.
    static let segmentedTrackInset: CGFloat = 2
    /// Horizontal padding inside one item.
    static let segmentedItemPadding: CGFloat = 12

    // MARK: Keyboard focus (switch and segmented control)

    /// Width of the keyboard focus ring around a switch or a segmented control (spec §9: 2 pt `AccentColor`).
    static let settingsFocusRingWidth: CGFloat = 2
    /// Gap between the control's edge and its focus ring (the ring sits outside the shape).
    static let settingsFocusRingGap: CGFloat = 1

    // MARK: Switch

    /// Width of a switch's track.
    static let switchWidth: CGFloat = 34
    /// Height of a switch's track.
    static let switchHeight: CGFloat = 20
    /// Inset of the knob inside the track.
    static let switchKnobInset: CGFloat = 2

    // MARK: Theme swatches (one row of six)

    /// Inset of the swatch row inside its box.
    static let themeSwatchBoxPadding: CGFloat = 10
    /// Width of one swatch.
    static let themeSwatchWidth: CGFloat = 88
    /// Height of one swatch (spec §2: 52 pt).
    static let themeSwatchHeight: CGFloat = 52
    /// Gap between swatch cards.
    static let themeCardSpacing: CGFloat = 4
    /// Width of the accent ring around the current theme's swatch.
    static let themeSelectionRingWidth: CGFloat = 2.5
    /// Gap between the ring and the swatch.
    static let themeSelectionRingGap: CGFloat = 3
    /// Gap between the swatch and the theme name under it.
    static let themeCardCaptionSpacing: CGFloat = 6
    /// The theme's accent square at the swatch's top-leading corner.
    static let themeSwatchAccentSize: CGFloat = 10
    /// Inset of the accent square from the swatch's corner.
    static let themeSwatchAccentInset: CGFloat = 8
    /// Where the swatch's mini panel starts from its leading edge.
    static let themeSwatchPanelLeading: CGFloat = 24
    /// Where the swatch's mini panel starts from its top edge (it runs off the trailing and bottom edges).
    static let themeSwatchPanelTop: CGFloat = 10
    /// How far a long theme name (Vietnamese) may shrink to fit under its swatch.
    static let themeSwatchNameMinimumScale: CGFloat = 0.8

    // MARK: Terminal preview

    /// Padding inside the terminal preview.
    static let terminalPreviewPadding: CGFloat = 12
    /// Extra space between the preview's lines.
    static let terminalPreviewLineSpacing: CGFloat = 2
}
