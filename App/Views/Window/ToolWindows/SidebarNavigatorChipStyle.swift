import SwiftUI

/// The navigator chip's button style: 26 pt high, 10 pt side padding, the `ChipPlate` of its state (raised when
/// selected, `HoverFill` on hover, sunk while pressed).
struct SidebarNavigatorChipStyle: ButtonStyle {
    let isSelected: Bool

    func makeBody(configuration: Configuration) -> some View {
        SidebarNavigatorChipBody(configuration: configuration, isSelected: isSelected)
    }
}
