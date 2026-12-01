import AppKit
import SwiftUI

/// Puts a test's own AppKit view (a `FocusableView` standing in for the view that had the keyboard) into hosted
/// SwiftUI content. Added straight to an `NSHostingController`'s view instead, it makes SwiftUI log the fault "Adding
/// '…' as a subview of NSHostingController.view is not supported". The slot keeps the view's own frame size.
struct HostedViewSlot: NSViewRepresentable {
    let view: NSView

    func makeNSView(context _: Context) -> NSView {
        view
    }

    func updateNSView(_: NSView, context _: Context) {}

    func sizeThatFits(_: ProposedViewSize, nsView: NSView, context _: Context) -> CGSize? {
        nsView.frame.size
    }
}
