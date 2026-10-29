import AppKit
import SwiftUI

/// Puts a given `NSView` into a SwiftUI hierarchy, so a test can read where SwiftUI placed it.
struct FrameProbe: NSViewRepresentable {
    let view: NSView

    func makeNSView(context _: Context) -> NSView {
        view
    }

    func updateNSView(_: NSView, context _: Context) {}
}
