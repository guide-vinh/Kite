@testable import Kite

/// Records the rail's accessibility announcements instead of posting them.
@MainActor
final class FakeProjectRailAnnouncer: ProjectRailAnnouncing {
    private(set) var announcements: [String] = []

    func announce(_ message: String) {
        announcements.append(message)
    }
}
