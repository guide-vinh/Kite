/// The colours of the Floating Glass Settings controls (spec §9). Pure (`SettingsControlStyleTests`).
enum SettingsControlStyle {
    /// A switch's track: `AccentColor` when on and enabled; otherwise the neutral off track, `SecondaryLabel` at
    /// `switchTrackOpacity` (UX2-23: the blue-tinted `SelectionUnfocused` made an off switch look half on; UX2-38: a
    /// disabled switch never shows the accent). The knob is white.
    static func switchTrack(isOn: Bool, isEnabled: Bool = true) -> ColorAssetName {
        isOn && isEnabled ? .accentColor : .secondaryLabel
    }

    /// The opacity of the track colour: full for the accent, `Layout.switchOffTrackOpacity` for the neutral track.
    static func switchTrackOpacity(isOn: Bool, isEnabled: Bool = true) -> Double {
        isOn && isEnabled ? Layout.fullOpacity : Layout.switchOffTrackOpacity
    }

    /// A segmented control's track: `TabStripBackground` with a `Separator` edge (Fable's piece D review: the white
    /// `HoverFill` plate vanished on the white group box); the selected item is a raised chip (`ChipState.selected`).
    static let segmentedTrack: ColorAssetName = .tabStripBackground
    /// The edge of a segmented control's track.
    static let segmentedTrackEdge: ColorAssetName = .separator
    /// A text field's plate (the Keymap search field): the segmented track's fill and edge, so it sits in its group
    /// like the other Settings controls in every theme (brief 37: the system's rounded field is near black in dark).
    static let textFieldFill: ColorAssetName = segmentedTrack
    /// The edge of a text field's plate.
    static let textFieldEdge: ColorAssetName = segmentedTrackEdge
    /// A text field's typed text.
    static let textFieldText: ColorAssetName = .label
    /// A text field's placeholder.
    static let textFieldPlaceholder: ColorAssetName = .secondaryLabel
    /// The selected segment: the editor tab's raised chip (`ChipFill`, a 1 pt `ChipHighlight` inner edge — `Separator`
    /// in High Contrast — and the `Elevation.chip` shadow in `ChipShadow`), one source for both (round 3 item 2).
    static let segmentedChip: ChipState = .selected

    /// A segmented item's text: `Label` when selected, `SecondaryLabel` otherwise.
    static func segmentedItem(isSelected: Bool) -> ColorAssetName {
        isSelected ? .label : .secondaryLabel
    }

    /// A theme swatch's name: `Label` for the current theme, `SecondaryLabel` otherwise.
    static func swatchName(isSelected: Bool) -> ColorAssetName {
        isSelected ? .label : .secondaryLabel
    }

    /// The keyboard focus ring of a switch or a segmented control (2 pt, outside the shape).
    static let focusRing: ColorAssetName = .accentColor

    /// The ring around the current theme's swatch.
    static let swatchRing: ColorAssetName = .accentColor
}
