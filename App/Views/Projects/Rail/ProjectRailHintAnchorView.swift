import AppKit

/// The view `ProjectRailHintAnchor` places behind a rail tile: the hint is placed from its frame. It reports being
/// hidden (`onHide`), also with an ancestor: a keyboard project switch hides the project's rail but leaves it in the
/// window, and a hidden view gets no hover exit, so the hint (a child window) would stay over the shown project
/// (review A m1).
final class ProjectRailHintAnchorView: NSView {
    var onHide: (() -> Void)?

    override func viewDidHide() {
        super.viewDidHide()
        onHide?()
    }
}
