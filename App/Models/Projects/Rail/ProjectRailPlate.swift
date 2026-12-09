/// The plate behind a rail tile, an expanded rail row or a rail footer control, on the glass
/// (`docs/design/floating-glass/spec.md` §9, handoff item 8): none at rest; `HoverFill` when hovered; `PressedFill`
/// when pressed (no shadow, it sinks); the current project's plate is `PressedFill` with a 1 pt `PanelStroke` edge
/// and the chip shadow (`Elevation.chip`, `ChipShadow`), next to the accent bar. Pure; the views draw what it says.
enum ProjectRailPlate: Sendable, Equatable {
    case none
    case hover
    case pressed
    case current

    /// Pressed wins over current, current over hover.
    static func resolve(isCurrent: Bool, isHovered: Bool, isPressed: Bool) -> ProjectRailPlate {
        if isPressed {
            return .pressed
        }
        if isCurrent {
            return .current
        }
        return isHovered ? .hover : .none
    }

    /// The plate's fill, or `nil` for none.
    var fill: ColorAssetName? {
        switch self {
        case .none: nil
        case .hover: .hoverFill
        case .pressed, .current: .pressedFill
        }
    }

    /// The plate's 1 pt inner edge, or `nil` for none: only the current project's plate.
    var edge: ColorAssetName? {
        self == .current ? .panelStroke : nil
    }

    /// Whether the plate casts the chip shadow: only the current project's raised plate.
    var castsShadow: Bool {
        self == .current
    }

    /// Whether text on the plate uses `Label` for its second line: on the pressed plate Secondary is not measured
    /// (Kite Sky dark: 4.08 on the glow + `PressedFill`, `docs/design/themes/rail.py`).
    var usesLabelForSecondaryText: Bool {
        fill == .pressedFill
    }
}
