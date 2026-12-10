import AppKit
import SwiftUI

/// An AppKit material behind SwiftUI content (the sidebar material has no SwiftUI `Material` equivalent). It blends
/// with what is behind the window and follows the window's active state, like a native sidebar.
struct MaterialBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material

    func makeNSView(context _: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.blendingMode = .behindWindow
        view.state = .followsWindowActiveState
        view.material = material
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context _: Context) {
        view.material = material
    }
}
