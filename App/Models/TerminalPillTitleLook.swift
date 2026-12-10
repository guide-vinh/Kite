import SwiftUI

/// The colour role of a terminal pill's title (brief 43 A2). The title is text a user reads, so it never drops below
/// the theme's secondary-text level: it is not faded with the pill's marks in a window that is not key
/// (`InactiveWindowDimming.tab`, 0.4 for an unselected pill, which drew the titles at 1.8–2.8:1). The selected
/// pill's title is `Label` in the key window and `SecondaryLabel` otherwise (the window's "inactive" cue, still
/// readable); every other title is `SecondaryLabel`. Opacity is always full. Pure (`TerminalPillTitleContrastTests`).
enum TerminalPillTitleLook: Sendable, Equatable {
    case label
    case secondaryLabel

    static func resolve(isSelected: Bool, controlActiveState: ControlActiveState) -> Self {
        isSelected && controlActiveState != .inactive ? .label : .secondaryLabel
    }

    /// The title's opacity: full in every state (only the marks and the close button dim).
    var opacity: Double {
        Layout.fullOpacity
    }

    /// The colour in `palette`.
    func color(in palette: Palette) -> Color {
        switch self {
        case .label: palette.label
        case .secondaryLabel: palette.secondaryLabel
        }
    }
}
