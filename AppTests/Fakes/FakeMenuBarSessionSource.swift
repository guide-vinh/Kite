import Foundation
@testable import Kite
import Observation

/// A `MenuBarSessionSource` with set facts; records the projects an AI session was started in. Observable, as the
/// registry is, so the status item controller follows its changes.
@MainActor
@Observable
final class FakeMenuBarSessionSource: MenuBarSessionSource {
    var menuBarProjects: [MenuBarProjectFacts] = []
    /// The projects that can start an AI session.
    var startable: Set<URL> = []
    private(set) var started: [URL] = []

    func canStartAISession(in url: URL) -> Bool {
        startable.contains(url)
    }

    func startAISession(in url: URL) {
        started.append(url)
    }
}
