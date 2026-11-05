/// The look of a Floating Glass chip (an editor tab, a terminal pill, a navigator item), from
/// `docs/design/floating-glass/spec.md` §9: at rest nothing is drawn; hover is a `HoverFill` plate
/// (`TabStripBackground`
/// on the terminal panel, `ChipSurface`); selected is the
/// raised chip (`ChipFill`, a 1 pt `ChipHighlight` inner edge, `ChipShadow`); pressed "sinks" (`ChipFill` with a
/// `PanelStroke` edge and no shadow). In High Contrast the raised chip's edge is `Separator` (its highlight and shadow
/// tokens are transparent there). Pure; the views draw what it says (`ChipPlate`).
enum ChipState: Sendable, Equatable {
    case rest
    case hover
    case selected
    case pressed

    /// Pressed wins over selected, selected over hover.
    static func resolve(isSelected: Bool, isHovered: Bool, isPressed: Bool) -> ChipState {
        if isPressed {
            return .pressed
        }
        if isSelected {
            return .selected
        }
        return isHovered ? .hover : .rest
    }

    /// The plate's fill on `surface`, or `nil` for none (the hover plate depends on the surface, `ChipSurface`).
    func fill(on surface: ChipSurface) -> ColorAssetName? {
        switch self {
        case .rest: nil
        case .hover: surface.hoverFill
        case .selected, .pressed: .chipFill
        }
    }

    /// The plate's 1 pt inner edge, or `nil` for none.
    func edge(theme: ThemeID) -> ColorAssetName? {
        switch self {
        case .rest, .hover: nil
        case .selected: theme == .highContrast ? .separator : .chipHighlight
        case .pressed: .panelStroke
        }
    }

    /// Whether the plate casts the chip shadow (`Elevation.chip`, `ChipShadow`): only the raised chip.
    var castsShadow: Bool {
        self == .selected
    }
}
