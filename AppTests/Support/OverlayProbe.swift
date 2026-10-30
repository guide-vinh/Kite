import AppKit
import SwiftUI

/// SwiftUI host of a plain `NSView`, layered over the window as an overlay control would be (AppKit overlays in
/// hit-test checks). The view is created by the test so it can compare the hit view by identity.
struct OverlayProbe: NSViewRepresentable {
    let view: NSView

    func makeNSView(context _: Context) -> NSView {
        view
    }

    func updateNSView(_: NSView, context _: Context) {}
}
