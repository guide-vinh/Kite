import Foundation

/// What the Coordinator dashboard's actions go through (HUBV2), wired by the composition root to the existing flows:
/// the sessions board's router, the project window router, New AI Session, Send to Coordinator… and the
/// coordinator tab's paste (never Return).
struct HubDashboardActions {
    /// The tab, forward and focused (`TerminalNotificationRouter.open`).
    var jump: @MainActor (TerminalNotificationTarget) -> Void
    /// The project's window (validated and placed as Open Folder… does).
    var openProject: @MainActor (URL) async -> Void
    /// New AI Session in the project, opening it first when it is not open.
    var startSupervisor: @MainActor (URL) async -> Void
    /// Send to Coordinator… (G9) for the tab: its sheet, in the tab's window.
    var send: @MainActor (TerminalNotificationTarget) async -> Void
    /// Types `text` at the hub's Coordinator prompt without Return; `false` when Claude Code does not run there.
    var typeInCoordinator: @MainActor (_ hub: URL, _ text: String) async -> Bool
    /// Shows `error` in the hub window's banner.
    var report: @MainActor (_ hub: URL, _ error: any Error) -> Void

    /// Actions that do nothing (renders, previews).
    static let none = HubDashboardActions(
        jump: { _ in }, openProject: { _ in }, startSupervisor: { _ in }, send: { _ in },
        typeInCoordinator: { _, _ in false }, report: { _, _ in }
    )
}
