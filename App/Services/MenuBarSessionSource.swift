import Foundation

/// What the menu bar's AI sessions read from the open projects and start in them (step 51; implemented by
/// `WorkspaceRegistry`, a fake in tests). Reads are observation-tracked when the implementation is `@Observable`, so
/// the view model follows opens, closes, agent detection rounds, state changes and bell marks without polling them.
@MainActor
protocol MenuBarSessionSource: AnyObject {
    /// Every open project in rail order, each with its tabs that run an AI agent now (the last probe round's
    /// `agentKind(ofTab:)`, on a running shell).
    var menuBarProjects: [MenuBarProjectFacts] { get }
    /// Whether the open project `url` can start an AI session now (`TerminalTabsViewModel.canStartAISession`).
    func canStartAISession(in url: URL) -> Bool
    /// Starts an AI session in the open project `url` (`TerminalTabsViewModel.newAISession()`); a URL that is not
    /// open does nothing.
    func startAISession(in url: URL)
}
