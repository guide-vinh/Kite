import SwiftUI

/// The single place that decides how the window's title bar and toolbar look (round 3, Option A: no title band):
/// the hidden title (still set, for the Window menu, Mission Control and VoiceOver; the toolbar's title item is removed
/// so it covers no content), the empty toolbar, the title-bar style (`WindowChromeConfigurator`)
/// and the traffic-light geometry it publishes as `\.titlebarGeometry`. Apply it once to the window content
/// (`RootView`); the scene-level toolbar style is `Scene.windowChromeToolbarStyle()`. Changing the chrome means
/// changing only `App/Views/Window/`.
struct WindowChromeModifier: ViewModifier {
    let chrome: WindowChrome
    let title: String
    @State private var geometry = TitlebarGeometry.measuredDefault
    @Environment(\.toolbarTitleRemoval) private var titleRemoval

    func body(content: Content) -> some View {
        withoutToolbarTitle(content)
            .environment(\.titlebarGeometry, geometry)
            .background {
                WindowChromeConfigurator(chrome: chrome) { measured in
                    if measured != geometry {
                        geometry = measured
                    }
                }
            }
            .navigationTitle(title)
            // Welcome's toolbar is not hidden: hiding the window toolbar takes the title bar's close, minimise and zoom
            // buttons with it on macOS 27 (FIXBASICS, BASICS2 bug 7). Welcome has no toolbar items, so none shows.
    }

    /// Removes the toolbar's title item (the window title stays set). Its title view spans the main column's top row
    /// whenever SwiftUI makes the title visible again (on a navigation title change) and sat above the content there,
    /// taking the clicks meant for the editor tabs and the window-drag space (hosted hit tests, brief 21 fix rounds 1
    /// and 2). macOS 15+ removes it through SwiftUI. macOS 14 has no such API: its branch
    /// (`ToolbarTitleRemoval.appKit`, which hosted tests can force) leaves the content as is and relies on
    /// `WindowChromeView` keeping `titleVisibility` hidden, which takes the title view out of the toolbar.
    @ViewBuilder
    private func withoutToolbarTitle(_ content: Content) -> some View {
        if #available(macOS 15.0, *), titleRemoval == .swiftUI {
            content.toolbar(removing: .title)
        } else {
            content
        }
    }
}

extension View {
    /// Applies `WindowChromeModifier`.
    func windowChrome(_ chrome: WindowChrome, title: String) -> some View {
        modifier(WindowChromeModifier(chrome: chrome, title: title))
    }
}
