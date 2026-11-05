/// The colours of a Settings tab chip (Floating Glass spec §2, §9; piece D): the tabs sit on the shell in the 52 pt
/// title area. The selected tab is a raised chip (`ChipFill`, `ChipHighlight`, chip shadow) with an `AccentColor` glyph
/// and a semibold `Label` label; the others are `SecondaryLabel` with no plate (hover `HoverFill`). This replaces the
/// native toolbar whose selected label was invisible (Fable M3) and piece C's interim `AccentSoft` plate. Pure
/// (`SettingsTabBarTests`).
enum SettingsTabStyle: Sendable, Equatable {
    case selected
    case unselected

    init(isSelected: Bool) {
        self = isSelected ? .selected : .unselected
    }

    /// The label's colour.
    var foreground: ColorAssetName {
        self == .selected ? .label : .secondaryLabel
    }

    /// The glyph's colour (spec §7: `AccentColor` only when "on").
    var glyph: ColorAssetName {
        self == .selected ? .accentColor : .secondaryLabel
    }

    /// The chip's plate when hovered or not, and pressed or not.
    func chipState(isHovered: Bool, isPressed: Bool) -> ChipState {
        ChipState.resolve(isSelected: self == .selected, isHovered: isHovered, isPressed: isPressed)
    }

    /// The surface the tabs sit on: the shell (measured flat; the selected chip itself is opaque `ChipFill`).
    static let surface: ColorAssetName = .shellBackground
}
