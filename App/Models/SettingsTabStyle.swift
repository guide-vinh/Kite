/// The colours of a Settings tab (Fable review of piece A, M3): the native toolbar drew the selected tab's label
/// invisible (white on a white segment). Until piece D's chips, the selected tab is `Label` text and glyph on an
/// `AccentSoft` plate; the others are `SecondaryLabel` with no plate. Pure (`SettingsTabStyleTests`).
enum SettingsTabStyle: Sendable, Equatable {
    case selected
    case unselected

    init(isSelected: Bool) {
        self = isSelected ? .selected : .unselected
    }

    /// The label's and glyph's colour.
    var foreground: ColorAssetName {
        self == .selected ? .label : .secondaryLabel
    }

    /// The plate behind the tab, or `nil` for none.
    var plate: ColorAssetName? {
        self == .selected ? .accentSoft : nil
    }

    /// The surface the tab bar sits on (the Settings content background, `SettingsPane`).
    static let surface: ColorAssetName = .contentBackground
}
