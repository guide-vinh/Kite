/// The colours of the Floating Glass Settings controls (spec §9). Pure (`SettingsControlStyleTests`).
enum SettingsControlStyle {
    /// A switch's track: `AccentColor` when on, `SelectionUnfocused` when off (the knob is white).
    static func switchTrack(isOn: Bool) -> ColorAssetName {
        isOn ? .accentColor : .selectionUnfocused
    }

    /// A segmented control's track: `HoverFill` with a `Separator` edge; the selected item is a raised chip
    /// (`ChipState.selected`).
    static let segmentedTrack: ColorAssetName = .hoverFill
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

    /// The ring around the current theme's swatch.
    static let swatchRing: ColorAssetName = .accentColor
}
