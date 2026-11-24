import Foundation

/// What the menu bar reads of one open project (`MenuBarSessionSource`, steps 51, 52): its rail name, its branch and
/// the tabs that run an AI agent now, in tab order.
struct MenuBarProjectFacts: Sendable, Equatable {
    /// The project's canonical folder URL (`Project.url`).
    let url: URL
    /// The rail's name (`ProjectRailItem.name`, the folder's name).
    let name: String
    /// The HEAD text the rail shows ("main", "Detached at 1a2b3c4"); `nil` when not a repository or not read yet.
    let branch: String?
    let agentTabs: [MenuBarTabFacts]

    init(url: URL, name: String, branch: String? = nil, agentTabs: [MenuBarTabFacts]) {
        self.url = url
        self.name = name
        self.branch = branch
        self.agentTabs = agentTabs
    }
}
