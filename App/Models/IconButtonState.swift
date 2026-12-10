/// A 24 × 24 icon button's plate (Floating Glass spec §9): none at rest; on hover `CardBackground` on a panel or
/// `HoverFill` on the glass; pressed `TabStripBackground` on a panel or `PressedFill` on the glass; "on" (a toggled
/// option) `AccentSoft` with an `AccentText` glyph. The glyph is `SecondaryLabel` otherwise. Pure
/// (`MicroDetailsTests`).
enum IconButtonState: Sendable, Equatable {
    case rest
    case hover
    case pressed
    case on

    /// Pressed wins over on, on over hover.
    static func resolve(isOn: Bool, isHovered: Bool, isPressed: Bool) -> IconButtonState {
        if isPressed {
            return .pressed
        }
        if isOn {
            return .on
        }
        return isHovered ? .hover : .rest
    }

    /// The plate on `surface`, or `nil` for none.
    func fill(on surface: IconButtonSurface) -> ColorAssetName? {
        switch self {
        case .rest: nil
        case .hover: surface == .panel ? .cardBackground : .hoverFill
        case .pressed: surface == .panel ? .tabStripBackground : .pressedFill
        case .on: .accentSoft
        }
    }

    /// The glyph's colour.
    var glyph: ColorAssetName {
        self == .on ? .accentText : .secondaryLabel
    }
}

/// What an icon button sits on ("glass lights up, panels dim", spec §1.5).
enum IconButtonSurface: Sendable, Equatable {
    /// An opaque panel (editor, terminal, a card).
    case panel
    /// The shell.
    case glass
}
