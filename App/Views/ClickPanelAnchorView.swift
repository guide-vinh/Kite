import AppKit

/// The view `ClickPanelAnchor` places behind its button: the card is placed from its frame, and a click inside it is
/// the button's own (it toggles the card). It never takes a click itself.
final class ClickPanelAnchorView: NSView {
    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }
}
