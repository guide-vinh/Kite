import SwiftUI

/// UX1-12: chrome that acts on the click that brings the window back from another app (terminal pills, New Tab, the
/// project rail, file tree rows, Changes rows). Elsewhere that click only activates the window, as macOS does by
/// default; the terminal and the editor text never get this, so a first click there never types, places a caret or
/// selects.
///
/// SwiftUI's own hosting views are what the window hit-tests for this content (for a `List` row, its private cell
/// hosting view), and the window asks that view's `acceptsFirstMouse`; it answers from the SwiftUI content under the
/// point (a `Button` already says yes). `allowsWindowActivationEvents` is how SwiftUI lets a gesture answer yes, so no
/// AppKit wrapper of ours could be the hit view of a row without taking its clicks, drags and menus (measured,
/// `FirstClickChromeHostedTests`). It exists from macOS 15; on macOS 14 the chrome keeps the default (the click only
/// activates the window).
///
/// An activating click is not counted toward a double tap (measured in the never-active test app: a pill's double
/// click no longer renames there), so a double click that starts in another app acts as one click; in the key window
/// both clicks are ordinary and the double tap is unchanged (`\.takesFirstClicks` lets a hosted test model that).
struct FirstClickChrome: ViewModifier {
    @Environment(\.takesFirstClicks) private var takesFirstClicks

    /// Plain `return`s, not a view builder: a builder's `if #available` wraps the content in an `AnyView`, and a `List`
    /// whose rows are `AnyView`s walks every row on each change (the Files tree stalled with 500 rows, TREESTALL).
    func body(content: Content) -> some View {
        if #available(macOS 15.0, *) {
            return content.allowsWindowActivationEvents(takesFirstClicks ? true : nil) // nil: the default.
        }
        return content
    }
}

extension View {
    /// Acts on the click that activates the window (`FirstClickChrome`); only for the chrome named there.
    func takesFirstClick() -> some View {
        modifier(FirstClickChrome())
    }
}
