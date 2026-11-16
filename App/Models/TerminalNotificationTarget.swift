import Foundation

/// The terminal tab a background notification is about (step 50 W4), carried in the notification's `userInfo` and
/// read back when it is clicked. Holds no text of the tab.
struct TerminalNotificationTarget: Sendable, Equatable {
    private static let projectKey = "project"
    private static let tabKey = "tab"
    private static let identifierPrefix = "kite.terminal.tab."

    /// The project's canonical folder URL (`Project.url`).
    let project: URL
    let tab: UUID

    init(project: URL, tab: UUID) {
        self.project = project
        self.tab = tab
    }

    /// `nil` unless `userInfo` holds a project URL and a tab id.
    init?(userInfo: [String: String]) {
        guard let projectText = userInfo[Self.projectKey], let project = URL(string: projectText), project.isFileURL,
              let tabText = userInfo[Self.tabKey], let tab = UUID(uuidString: tabText)
        else {
            return nil
        }
        self.init(project: project, tab: tab)
    }

    var userInfo: [String: String] {
        [Self.projectKey: project.absoluteString, Self.tabKey: tab.uuidString]
    }

    /// One identifier per tab, so a new notification of the tab replaces its last one.
    var identifier: String {
        Self.identifier(of: tab)
    }

    static func identifier(of tab: UUID) -> String {
        identifierPrefix + tab.uuidString
    }
}
