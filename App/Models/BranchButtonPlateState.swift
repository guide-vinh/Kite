/// The look of the branch button's plate (git spec §1): nothing at rest, `HoverFill` on hover, `PressedFill` while
/// pressed, the raised chip while the popup is up, and `HoverFill` with a 2 pt `AccentColor` ring with keyboard focus.
/// Pure; `BranchButtonPlate` draws what it says.
enum BranchButtonPlateState: Sendable, Equatable, CaseIterable {
    case rest
    case hover
    case pressed
    case open
    case focused

    /// Pressed wins over open, open over keyboard focus, focus over hover.
    static func resolve(isOpen: Bool, isPressed: Bool, isFocused: Bool, isHovered: Bool) -> BranchButtonPlateState {
        if isPressed {
            return .pressed
        }
        if isOpen {
            return .open
        }
        if isFocused {
            return .focused
        }
        return isHovered ? .hover : .rest
    }

    /// The plate's fill, or `nil` for none.
    var fill: ColorAssetName? {
        switch self {
        case .rest: nil
        case .hover, .focused: .hoverFill
        case .pressed: .pressedFill
        case .open: .chipFill
        }
    }

    /// The raised chip's 1 pt edge, or `nil` for none (`Separator` in High Contrast, like `ChipState`).
    func edge(theme: ThemeID) -> ColorAssetName? {
        guard self == .open else { return nil }
        return theme == .highContrast ? .separator : .chipHighlight
    }

    var castsShadow: Bool {
        self == .open
    }

    var showsFocusRing: Bool {
        self == .focused
    }
}
