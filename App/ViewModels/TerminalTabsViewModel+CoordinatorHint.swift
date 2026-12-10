import CoreKit
import Foundation

/// The hub window's one-time hint (HUBINTRO) and the rail tile's state (`CoordinatorTileState`): when the coordinator
/// starts (`startCoordinatorSession`), the hub's terminal shows "Try: “…”" over its tabs until dismissed; once
/// dismissed (`AppSettings.coordinatorHubHintDismissed`) it never shows again.
extension TerminalTabsViewModel {
    /// The coordinator tab's state for the rail's tile; `nil` without a coordinator tab here.
    var coordinatorTileState: CoordinatorTileState? {
        guard let tab = coordinatorTab else {
            return nil
        }
        return CoordinatorTileState.resolve(
            isAgentRunning: tab.isRunning && agentKind(ofTab: tab.id) == .claude,
            agentState: tab.agentState,
            bellMarked: tab.bell.isMarked
        )
    }

    /// Shows the hint unless it was dismissed before.
    func showCoordinatorHintIfNeeded() {
        guard !aiSession.settings.value(for: AppSettings.coordinatorHubHintDismissed) else {
            return
        }
        showsCoordinatorHint = true
    }

    /// The hint's ×: hides it here and for good.
    func dismissCoordinatorHint() {
        showsCoordinatorHint = false
        aiSession.settings.set(true, for: AppSettings.coordinatorHubHintDismissed)
    }
}
