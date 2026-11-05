import SwiftUI

/// How a list row shows selection. Kite draws its own selection (`SelectionBackgroundView`) over the native one,
/// because the native emphasized fill cannot be tinted to `SelectionFill` and the native unfocused grey is nearly
/// invisible on the glass. `List` keeps the selection itself (keyboard, accessibility); this only decides the look,
/// from the same inputs AppKit uses: the row is selected, its list has focus, the window is key.
///
/// The plate (Floating Glass spec §9, handoff item 7): hover = `HoverFill`; focused = `SelectionFill` (with a 1 pt
/// `PanelStroke` edge in Kite Sky dark and High Contrast, spec §15 Q4); unfocused = the raised `PressedFill` chip
/// with a `PanelStroke` edge and the chip shadow. `SelectionUnfocused` is no longer drawn in lists.
enum RowSelectionStyle: Equatable {
    /// Not selected.
    case none
    /// Selected in the focused list of the key window: `SelectionFill`, white text.
    case focused
    /// Selected while the list or the window is not focused: the `PressedFill` chip, label text.
    case unfocused

    init(isSelected: Bool, isListFocused: Bool, isWindowKey: Bool) {
        if !isSelected {
            self = .none
        } else if isListFocused, isWindowKey {
            self = .focused
        } else {
            self = .unfocused
        }
    }

    /// The prominence the row's content reads to pick white (`onSelection`) or normal colours.
    var prominence: BackgroundProminence {
        self == .focused ? .increased : .standard
    }

    /// The plate's fill, or `nil` for none (a hovered row that is not selected shows `HoverFill`).
    func fill(isHovered: Bool) -> ColorAssetName? {
        switch self {
        case .none: isHovered ? .hoverFill : nil
        case .focused: .selectionFill
        case .unfocused: .pressedFill
        }
    }

    /// The plate's 1 pt inner edge, or `nil`: the unfocused chip always; the focused fill where it sits under 3:1
    /// from the shell (Kite Sky dark 2.91, High Contrast dark 2.93; spec §11, Q4: Kite Sky dark and High Contrast).
    func edge(theme: ThemeID, isDark: Bool) -> ColorAssetName? {
        switch self {
        case .none: nil
        case .focused: theme == .highContrast || (theme == .kiteSky && isDark) ? .panelStroke : nil
        case .unfocused: .panelStroke
        }
    }

    /// Whether the plate casts the chip shadow (`Elevation.chip`, `ChipShadow`): only the unfocused chip.
    var castsShadow: Bool {
        self == .unfocused
    }
}
