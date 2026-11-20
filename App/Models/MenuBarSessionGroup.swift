import Foundation

/// One project's AI sessions in the menu bar's popover (step 51), tabs in tab order.
struct MenuBarSessionGroup: Sendable, Equatable, Identifiable {
    /// The project's canonical folder URL (`Project.url`).
    let projectURL: URL
    let projectName: String
    let rows: [MenuBarSessionRow]

    var id: URL {
        projectURL
    }
}
