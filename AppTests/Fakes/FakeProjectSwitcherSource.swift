import Foundation
@testable import Kite
import Observation

/// Scripted `ProjectSwitcherSource`: counts every read and folder check, so a test can prove the switcher touches
/// nothing until `present`; a check can be held open until `releaseCheck()`.
@MainActor
@Observable
final class FakeProjectSwitcherSource: ProjectSwitcherSource {
    var open: [ProjectRailItem]
    var recents: [RecentProjectItem]
    /// Folder checks wait for `releaseCheck()`.
    @ObservationIgnored var holdsCheck = false
    @ObservationIgnored private(set) var readCount = 0
    @ObservationIgnored private(set) var checkCount = 0
    @ObservationIgnored private(set) var removed: [URL] = []
    @ObservationIgnored private var waiting: [CheckedContinuation<Void, Never>] = []

    init(open: [ProjectRailItem] = [], recents: [RecentProjectItem] = []) {
        self.open = open
        self.recents = recents
    }

    var openProjects: [ProjectRailItem] {
        readCount += 1
        return open
    }

    var recentProjects: [RecentProjectItem] {
        readCount += 1
        return recents
    }

    func refreshRecents() async {
        checkCount += 1
        guard holdsCheck else {
            return
        }
        await withCheckedContinuation { waiting.append($0) }
    }

    func releaseCheck() {
        waiting.forEach { $0.resume() }
        waiting = []
    }

    func removeRecent(_ url: URL) {
        removed.append(url)
        recents.removeAll { $0.url == url }
    }
}
