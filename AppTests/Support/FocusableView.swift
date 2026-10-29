import AppKit

/// A plain view that accepts first responder, standing in for a terminal session view in focus tests.
final class FocusableView: NSView {
    override var acceptsFirstResponder: Bool {
        true
    }
}
