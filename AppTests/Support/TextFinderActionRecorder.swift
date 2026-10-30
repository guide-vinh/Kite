import AppKit

/// A first responder that records the text-finder actions it receives (the sender's tag).
final class TextFinderActionRecorder: NSView {
    private(set) var receivedTags: [Int] = []

    override var acceptsFirstResponder: Bool {
        true
    }

    override func performTextFinderAction(_ sender: Any?) {
        if let item = sender as? NSMenuItem {
            receivedTags.append(item.tag)
        }
    }
}
