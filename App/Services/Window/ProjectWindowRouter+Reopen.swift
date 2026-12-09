import Foundation

/// The Dock icon's click and the menu bar's Open Kite (FR-PRJ-13): one decision (`AppReopenAction`), carried out with
/// the same openers every project open uses.
extension ProjectWindowRouter {
    /// Returns whether Kite handled the click; `false` leaves it to the system. `frontsWindow`: also bring a project
    /// window that is on screen forward (Open Kite); a Dock click leaves the windows' order as it was.
    @discardableResult
    func reopenApp(frontsWindow: Bool = false) -> Bool {
        switch AppReopenAction.action(for: reopenSituation) {
        case .leaveToSystem:
            return false
        case let .keep(id):
            if frontsWindow, let id {
                bringForward(id)
            }
        case let .restore(id):
            bringForward(id)
        case .reopenLastClosed:
            if let id = windows.planLastClosedWindow() {
                windowOpener?(id)
            } else {
                welcomeOpener?()
            }
        case .showWelcome:
            welcomeOpener?()
        }
        return true
    }

    private var reopenSituation: AppReopenAction.Situation {
        let shown = windows.windowsByLastUse
        return AppReopenAction.Situation(
            isReady: isOpenAllowed() && windows.hasRestored && !windows.isTerminating,
            windows: shown,
            minimized: Set(shown.filter(isMinimized)),
            isOpeningWindow: !windows.windowsWithoutView.isEmpty,
            hasLastClosed: windows.lastClosed != nil
        )
    }
}
