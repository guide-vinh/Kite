import SwiftUI

/// Tells assistive apps which of a SwiftUI sheet's buttons is its default (Return) and which its cancel (Esc) button,
/// as an AppKit sheet does (A11Y; LIVE5 found neither on the coordinator's introduction). SwiftUI draws its buttons
/// itself, so `.keyboardShortcut(.defaultAction)` sets no `defaultButtonCell` and the sheet's window reports no
/// `AXDefaultButton` or `AXCancelButton`. Placed in the sheet's background: it finds the buttons by their
/// accessibility identifiers and sets the window's two attributes (`SheetAccessibilityButtonsView`), again when
/// an assistive app connects later.
struct SheetAccessibilityButtons: NSViewRepresentable {
    /// The default button's accessibility identifier.
    let defaultID: String
    /// The cancel button's accessibility identifier.
    let cancelID: String
    @Environment(\.accessibilityEnabled) private var isAccessibilityEnabled

    func makeNSView(context _: Context) -> SheetAccessibilityButtonsView {
        SheetAccessibilityButtonsView(defaultID: defaultID, cancelID: cancelID)
    }

    func updateNSView(_ view: SheetAccessibilityButtonsView, context _: Context) {
        view.update(defaultID: defaultID, cancelID: cancelID, isAccessibilityEnabled: isAccessibilityEnabled)
    }
}
