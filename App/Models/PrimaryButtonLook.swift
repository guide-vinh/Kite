/// The primary button's plate (Floating Glass spec §9): `PrimaryButtonFill` with white text and the chip shadow;
/// pressed `SelectionFill` without the shadow. Disabled is neutral (UX2-24): the `TabStripBackground` plate with a
/// `Separator` edge and the system's disabled text, no shadow, so it no longer reads as a dim or pressed blue button.
/// Pure (`PrimaryButtonLookTests`).
enum PrimaryButtonLook: Equatable {
    case normal
    case pressed
    case disabled

    init(isEnabled: Bool, isPressed: Bool) {
        if !isEnabled {
            self = .disabled
        } else {
            self = isPressed ? .pressed : .normal
        }
    }

    var fill: ColorAssetName {
        switch self {
        case .normal: .primaryButtonFill
        case .pressed: .selectionFill
        case .disabled: .tabStripBackground
        }
    }

    /// The plate's 1 pt inner edge: only the disabled plate, which would vanish on its panel without one.
    var edge: ColorAssetName? {
        self == .disabled ? .separator : nil
    }

    /// The title is the system's disabled text, not white.
    var usesDisabledText: Bool {
        self == .disabled
    }

    var castsShadow: Bool {
        self == .normal
    }
}
