import AppKit
import SwiftUI

/// Hosts `ProjectWindowObserverView` in a project window's content: window tabbing off, `onWillClose` on a real
/// close of the hosting window. Place it in the content's background.
struct ProjectWindowObserver: NSViewRepresentable {
    let onWillClose: () -> Void

    func makeNSView(context _: Context) -> ProjectWindowObserverView {
        let view = ProjectWindowObserverView()
        view.onWillClose = onWillClose
        return view
    }

    func updateNSView(_ view: ProjectWindowObserverView, context _: Context) {
        view.onWillClose = onWillClose
    }
}
