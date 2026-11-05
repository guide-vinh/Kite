/// The colours of the Floating Glass Settings controls (spec §9). Pure (`SettingsControlStyleTests`).
enum SettingsControlStyle {
    /// A switch's track: `AccentColor` when on, `SelectionUnfocused` when off (the knob is white).
    static func switchTrack(isOn: Bool) -> ColorAssetName {
        isOn ? .accentColor : .selectionUnfocused
    }

    /// A segmented control's track: `TabStripBackground` with a `Separator` edge (Fable's piece D review: the white
    /// `HoverFill` plate vanished on the white group box); the selected item is a raised chip (`ChipState.selected`).
    static let segmentedTrack: ColorAssetName = .tabStripBackground
    /// The edge of a segmented control's track.
    static let segmentedTrackEdge: ColorAssetName = .separator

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
