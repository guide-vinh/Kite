import AppKit

/// The view `ClickPanelAnchor` places behind its button: the card is placed from its frame, and a click inside it is
/// the button's own (it toggles the card). It never takes a click itself. It reports being hidden (`onHide`), also
/// with an ancestor: a project switch hides the project's views in the window but leaves them there, and the card,
/// a child window, would stay over the other project (review A M3).
final class ClickPanelAnchorView: NSView {
    var onHide: (() -> Void)?

    override func hitTest(_: NSPoint) -> NSView? {
        nil
    }

    override func viewDidHide() {
        super.viewDidHide()
        onHide?()
    }
}
