import Foundation

/// Where the sessions board's actions go (G3), set by the composition root over `TerminalNotificationRouter` and the
/// windows; fakes in tests.
@MainActor
struct SessionsBoardRouting {
    /// Kite forward on the tab, its terminal focused (`TerminalNotificationRouter.open`).
    let open: @MainActor (TerminalNotificationTarget) -> Void
    /// Kite forward on the tab, then G2's Review Session Changes for it (`TerminalNotificationRouter.review`).
    let review: @MainActor (TerminalNotificationTarget) -> Void
    /// Why the tab cannot be reviewed; `nil` when it can (`TerminalNotificationRouter.reviewUnavailableReason`).
    let reviewUnavailableReason: @MainActor (TerminalNotificationTarget) -> SessionChangesUnavailableReason?
    /// The selected terminal tab of the front project window's active project; `nil` without one.
    let selectedTab: @MainActor () -> TerminalNotificationTarget?
}
