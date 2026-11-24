import CoreGraphics

/// Sizes of the Floating Glass Settings window (`docs/design/floating-glass/spec.md` §2, §9; handoff item 12): the tab
/// chips on the shell, the floating body with its grouped boxes, the theme swatches, the segmented controls and
/// switches, and the terminal preview.
extension Layout {
    // MARK: Window

    /// The Settings window's fixed width.
    static let settingsWindowWidth: ScalableLength = 680
    /// The fixed height of the Settings window's content below its title bar: the tab bar and the pane (Fable's
    /// piece D review: 560, up from the spec's 520; brief 28 fix round 1: 600, so the default Appearance pane shows its
    /// last row without scrolling). The Terminal and Keymap panes may still scroll. Extra Large does not scale this:
    /// see `settingsContentHeightExtraLarge`. Until 0.1.1 this was the whole window's height, with the tab bar under
    /// the title bar; the window grew by the title bar when the tab bar moved below it (2026-11-19), so the pane kept
    /// its size.
    static let settingsContentHeight: ScalableLength = 600
    /// The content's height at Extra Large, 14 pt above the scaled 780 so the Terminal pane's last row is whole at the
    /// default terminal font size (user decision 2026-11-09). Not scaled.
    static let settingsContentHeightExtraLarge: CGFloat = 794

    /// The content's height (below the title bar) at `scale`.
    static func settingsContentHeight(at scale: UIScale) -> CGFloat {
        scale == UITextSize.extraLarge.scale ? settingsContentHeightExtraLarge : scale.length(settingsContentHeight)
    }

    /// The Settings window's height at `scale`: the content and the title bar above it.
    static func settingsWindowHeight(at scale: UIScale) -> CGFloat {
        settingsContentHeight(at: scale) + titlebarHeightWithoutToolbar
    }

    // MARK: Tab chips (in the 52 pt row below the title bar, on the shell)

    /// Height of the row that holds the tab chips, right below the title bar.
    static let settingsTabBarHeight: ScalableLength = 52
    /// Width of one tab chip (glyph over label).
    static let settingsTabWidth: ScalableLength = 76
    /// A tab chip is never narrower than this, so its label keeps a usable width at Small (ADR 0036). Not scaled.
    static let settingsTabMinWidth: CGFloat = 72

    /// The width of one tab chip at `scale`: the scaled width, not under `settingsTabMinWidth`.
    static func settingsTabChipWidth(at scale: UIScale) -> CGFloat {
        max(scale.length(settingsTabWidth), settingsTabMinWidth)
    }

    /// Height of one tab chip.
    static let settingsTabHeight: ScalableLength = 44
    /// Height of the box a tab's glyph is centred in (glyphs differ in height; the labels stay on one line).
    static let settingsTabGlyphBoxHeight: ScalableLength = 22
    /// Space between a tab's glyph and its label.
    static let settingsTabInnerSpacing: ScalableLength = 2
    /// Space between two tab chips.
    static let settingsTabSpacing: ScalableLength = 4

    // MARK: Body (one floating panel)

    /// Horizontal padding inside the body panel.
    static let settingsBodyHorizontalPadding: ScalableLength = 20
    /// Vertical padding inside the body panel.
    static let settingsBodyVerticalPadding: ScalableLength = 18
    /// Vertical gap between two groups.
    static let settingsSectionSpacing: ScalableLength = 20
    /// Gap between a group's title and its box.
    static let settingsGroupTitleGap: ScalableLength = 8
    /// Gap between a group's box and its footnote.
    static let settingsGroupFooterGap: ScalableLength = 6
    /// Side inset of a group's title and footnote (lined up with the rows' text).
    static let settingsGroupTitleInset: ScalableLength = 2

    // MARK: Keymap table

    /// Most height of the Keymap tab's scrolling shortcut table (about 11 rows); it is shorter when fewer rows match.
    /// Brief 41 B1: 320, down from 392, so the whole Keymap pane, the Shortcuts box's bottom edge and padding included,
    /// fits the window at every text size and the pane itself does not scroll (at Medium it shows 540 pt; with 392 its
    /// content ran to 604 pt; `KeymapTableFitTests`).
    static let keymapTableHeight: ScalableLength = 320
    /// Minimum height of one row of the shortcut table.
    static let keymapRowHeight: ScalableLength = 28
    /// Minimum width of the shortcut column (the longest key text, e.g. "⌃⇧⇥", right-aligned).
    static let keymapShortcutColumnWidth: ScalableLength = 72

    // MARK: Rows

    /// A row with one line (title and control).
    static let settingsRowHeight: ScalableLength = 40
    /// A row with a title and a hint (spec §2: 48 pt).
    static let settingsSwitchRowHeight: ScalableLength = 48
    /// Horizontal padding inside a row.
    static let settingsRowHorizontalPadding: ScalableLength = 12
    /// Vertical padding inside a row whose hint wraps.
    static let settingsRowVerticalPadding: ScalableLength = 7
    /// Least space between a row's text and its control.
    static let settingsRowControlGap: ScalableLength = 16
    /// Space between a row's title and its hint.
    static let settingsSwitchRowTextSpacing: ScalableLength = 2
    /// Space between a value and its stepper.
    static let settingsStepperGap: ScalableLength = 8

    // MARK: Text field

    /// Height of a Settings text field's plate (the Keymap search field), the segmented track's height.
    static let settingsTextFieldHeight: ScalableLength = 26
    /// The text line of a Settings text field (`SettingsTextField`; 13 pt at Medium): the default line height of its
    /// font (`NSLayoutManager.defaultLineHeight(for:)`), the height SwiftUI's `TextField` gave it when it measured
    /// right (at Large 18, where an `NSTextField` would ask 19), given explicitly so it never goes through SwiftUI's
    /// `TextField` layout (brief V1a).
    static let settingsTextFieldTextHeight = FindPopupFieldTextHeight(small: 15, medium: 16, large: 18, extraLarge: 20)
    /// Gap between the AI Session command field and its validation error.
    static let settingsAISessionErrorGap: ScalableLength = 4
    /// Space between two buttons of one Settings row (the coordinator folder's Clear and Choose…, step 52).
    static let settingsRowButtonGap: ScalableLength = 8
    /// Horizontal padding inside a Settings text field's plate.
    static let settingsTextFieldHorizontalPadding: ScalableLength = 8

    // MARK: Segmented control

    /// Height of a segmented control's track.
    static let segmentedTrackHeight: ScalableLength = 26
    /// Inset of the selected item's chip inside the track.
    static let segmentedTrackInset: ScalableLength = 2
    /// Horizontal padding inside one item.
    static let segmentedItemPadding: ScalableLength = 12

    // MARK: Keyboard focus (switch and segmented control)

    /// Width of the keyboard focus ring around a switch or a segmented control (spec §9: 2 pt `AccentColor`).
    static let settingsFocusRingWidth: CGFloat = 2
    /// Gap between the control's edge and its focus ring (the ring sits outside the shape).
    static let settingsFocusRingGap: CGFloat = 1

    // MARK: Switch

    /// Width of a switch's track.
    static let switchWidth: ScalableLength = 34
    /// Height of a switch's track.
    static let switchHeight: ScalableLength = 20
    /// Inset of the knob inside the track.
    static let switchKnobInset: ScalableLength = 2
    /// The off (and disabled) switch track: `SecondaryLabel` at this opacity, a neutral grey in every theme and mode
    /// (UX2-23); also the Amend toggle's off track.
    static let switchOffTrackOpacity: Double = 0.4
    /// A disabled Settings switch's knob and a disabled system control (the scrollback stepper) (review B-m6).
    static let settingsDisabledControlOpacity: Double = 0.5

    // MARK: Theme swatches (one row of six)

    /// Inset of the swatch row inside its box.
    static let themeSwatchBoxPadding: ScalableLength = 10
    /// Width of one swatch.
    static let themeSwatchWidth: ScalableLength = 88
    /// Height of one swatch (spec §2: 52 pt).
    static let themeSwatchHeight: ScalableLength = 52
    /// Gap between swatch cards.
    static let themeCardSpacing: ScalableLength = 4
    /// Width of the accent ring around the current theme's swatch.
    static let themeSelectionRingWidth: CGFloat = 2.5
    /// Gap between the ring and the swatch.
    static let themeSelectionRingGap: CGFloat = 3
    /// Gap between the swatch and the theme name under it.
    static let themeCardCaptionSpacing: ScalableLength = 6
    /// The theme's accent square at the swatch's top-leading corner.
    static let themeSwatchAccentSize: ScalableLength = 10
    /// Inset of the accent square from the swatch's corner.
    static let themeSwatchAccentInset: ScalableLength = 8
    /// Where the swatch's mini panel starts from its leading edge.
    static let themeSwatchPanelLeading: ScalableLength = 24
    /// Where the swatch's mini panel starts from its top edge (it runs off the trailing and bottom edges).
    static let themeSwatchPanelTop: ScalableLength = 10
    /// How far a long theme name (Vietnamese) may shrink to fit under its swatch.
    static let themeSwatchNameMinimumScale: CGFloat = 0.8

    // MARK: Terminal preview

    /// Padding inside the terminal preview.
    static let terminalPreviewPadding: CGFloat = 12
    /// Extra space between the preview's lines.
    static let terminalPreviewLineSpacing: CGFloat = 2
    /// Width of the preview's bar cursor and height of its underline cursor (the terminal's thin cursor, in points).
    static let terminalPreviewCursorThickness: CGFloat = 2
}
