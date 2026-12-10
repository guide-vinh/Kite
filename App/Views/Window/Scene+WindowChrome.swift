import SwiftUI

extension Scene {
    /// The window's toolbar style: the scene-level part of the window chrome (see `WindowChromeModifier`). A compact
    /// toolbar without title keeps the traffic lights at their standard position in a slim row (no title band).
    func windowChromeToolbarStyle() -> some Scene {
        windowToolbarStyle(.unifiedCompact(showsTitle: false))
    }
}
