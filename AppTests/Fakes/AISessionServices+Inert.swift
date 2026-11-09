import CoreKit
@testable import Kite

@MainActor
extension AISessionServices {
    /// For fixtures whose test never starts an AI session: a locator that answers "found" and a silent announcer.
    static func inert(settings: any SettingsStore) -> AISessionServices {
        AISessionServices(
            toolLocator: FakeAIToolLocator(), settings: settings, announcer: FakeProjectRailAnnouncer()
        )
    }
}
