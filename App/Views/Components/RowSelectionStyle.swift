import SwiftUI

/// How a list row shows selection. Kite Sky draws its own selection (`SelectionBackgroundView`) over the native one,
/// because the native emphasized fill cannot be tinted to `SelectionFill` and the native unfocused grey is nearly
/// invisible on the tinted sidebar. `List` keeps the selection itself (keyboard, accessibility); this only decides
/// the look, from the same inputs AppKit uses: the row is selected, its list has focus, the window is key.
enum RowSelectionStyle: Equatable {
    /// Not selected.
    case none
    /// Selected in the focused list of the key window: `SelectionFill`, white text.
    case focused
    /// Selected while the list or the window is not focused: `SelectionUnfocused`, label text.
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
}
