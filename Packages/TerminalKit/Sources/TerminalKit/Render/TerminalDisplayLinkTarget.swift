import AppKit

/// The display link's target: a `CADisplayLink` retains its target, so the view is held weakly here to avoid a
/// retain cycle. Once the view is gone the link is invalidated on its next tick.
@MainActor
final class TerminalDisplayLinkTarget: NSObject {
    weak var view: TerminalGridView?

    @objc func tick(_ link: CADisplayLink) {
        guard let view else {
            link.invalidate()
            return
        }
        view.renderNextFrame()
    }
}
