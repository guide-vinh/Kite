import AppKit
import SwiftUI

/// Applies `chrome` to the hosting window (see `WindowChromeView`) and reports its traffic-light geometry. Place it
/// in the content's background.
struct WindowChromeConfigurator: NSViewRepresentable {
    let chrome: WindowChrome
    let onGeometryChange: (TitlebarGeometry) -> Void

    func makeNSView(context _: Context) -> WindowChromeView {
        let view = WindowChromeView()
        view.onGeometryChange = onGeometryChange
        view.chrome = chrome
        return view
    }

    func updateNSView(_ view: WindowChromeView, context _: Context) {
        view.onGeometryChange = onGeometryChange
        view.chrome = chrome
        view.apply()
    }
}
