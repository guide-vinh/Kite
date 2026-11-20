import Foundation

/// What the menu bar reads of one open project (`MenuBarSessionSource`, step 51): its rail name and the tabs that run
/// an AI agent now, in tab order.
struct MenuBarProjectFacts: Sendable, Equatable {
    /// The project's canonical folder URL (`Project.url`).
    let url: URL
    /// The rail's name (`ProjectRailItem.name`, the folder's name).
    let name: String
    let agentTabs: [MenuBarTabFacts]
}
