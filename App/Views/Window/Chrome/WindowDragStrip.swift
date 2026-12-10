import SwiftUI

/// Title-bar behaviour for empty space in the main column's top row (there is no title band): the whole row while no
/// editor tab is open, and the space right of the tabs in the editor tab strip otherwise. Dragging it moves the
/// window; a double-click runs the system's title-bar double-click action (see `WindowDragView`).
/// `WindowDragGesture` would need macOS 15.
///
/// Hidden from accessibility: it is empty chrome, and SwiftUI counts a platform view in its accessibility hit test,
/// so a strip behind a tab chip answered with the band's group instead of the chip (TITLEZOOM8, hosted 48374471488,
/// TT.fullscreen; `TitlebarBandControlHitTests`). The window's own hit test, which moves the window and the title-band
/// monitor read, is unchanged.
struct WindowDragStrip: View {
    var body: some View {
        WindowDragViewHost()
            .accessibilityHidden(true)
    }
}
