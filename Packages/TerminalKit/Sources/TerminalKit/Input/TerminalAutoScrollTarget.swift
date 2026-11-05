import AppKit

/// The selection auto-scroll timer's target: a `Timer` retains its target, so the view is held weakly here. Once the
/// view is gone the timer is invalidated on its next tick (nothing else would stop it mid-drag).
@MainActor
final class TerminalAutoScrollTarget: NSObject {
    weak var view: TerminalGridView?

    init(view: TerminalGridView) {
        self.view = view
    }

    @objc func tick(_ timer: Timer) {
        guard let view else {
            timer.invalidate()
            return
        }
        view.autoScrollTimerDidFire()
    }
}
