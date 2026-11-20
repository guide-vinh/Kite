import SwiftUI

/// A whole-width item of the menu bar's AI sessions panel (step 51: a session row, a footer item): the whole item is
/// the click target; hover shows a `HoverFill` plate (radius `Layout.Radius.group`, inset `Layout.popupRowInset` from
/// the panel's sides, as a popup row's plate), pressing a `PressedFill` one. A disabled item shows neither.
struct MenuBarItemButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MenuBarItemButtonBody(label: configuration.label, isPressed: configuration.isPressed)
    }
}
