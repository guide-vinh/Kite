/// What a click on the Dock icon (or the menu bar's Open Kite) does to Kite's windows (FR-PRJ-13). Only project windows
/// count: Settings, the terms window, Welcome and the menu bar panel do not keep a project window from coming back.
enum AppReopenAction: Equatable, Sendable {
    /// Kite opens nothing of its own: the terms are not accepted, or the launch restore still runs.
    case leaveToSystem
    /// A project window is on screen, hidden with the app or on another Space (the one used last is named), or one is
    /// about to appear (`nil`): nothing is opened or restored.
    case keep(ProjectWindowID?)
    /// Every project window is minimised: the one used last is restored.
    case restore(ProjectWindowID)
    /// No project window is left: the one closed last comes back with its projects.
    case reopenLastClosed
    /// No project window is left and none was closed in this run.
    case showWelcome

    /// What the decision depends on, read once per click.
    struct Situation: Equatable, Sendable {
        /// The terms are accepted, the launch restore is done and the app is not quitting.
        var isReady = true
        /// The project windows with a view, most recently key first.
        var windows: [ProjectWindowID] = []
        var minimized: Set<ProjectWindowID> = []
        /// A project window was planned and has no view yet.
        var isOpeningWindow = false
        var hasLastClosed = false
    }

    static func action(for situation: Situation) -> Self {
        guard situation.isReady else {
            return .leaveToSystem
        }
        if let shown = situation.windows.first(where: { !situation.minimized.contains($0) }) {
            return .keep(shown)
        }
        if situation.isOpeningWindow {
            return .keep(nil)
        }
        if let lastUsed = situation.windows.first {
            return .restore(lastUsed)
        }
        return situation.hasLastClosed ? .reopenLastClosed : .showWelcome
    }
}
