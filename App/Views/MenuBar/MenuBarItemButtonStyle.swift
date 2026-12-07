import SwiftUI

/// A whole-width item of the menu bar's AI sessions panel (step 51: a session row, a footer item): the whole item is
/// the click target; hover shows a `HoverFill` plate (radius `Layout.Radius.group`, inset `Layout.popupRowInset` from
/// the panel's sides, as a popup row's plate), pressing a `PressedFill` one. The item with the
/// keyboard's focus (`isFocused`) shows the hover plate with a ring on its edge; its view turns the system's ring off,
/// which is drawn outside the item, where the panel cuts it. A disabled item shows none of these.
struct MenuBarItemButtonStyle: ButtonStyle {
    var isFocused = false

    func makeBody(configuration: Configuration) -> some View {
        MenuBarItemButtonBody(label: configuration.label, isPressed: configuration.isPressed, isFocused: isFocused)
    }
}
