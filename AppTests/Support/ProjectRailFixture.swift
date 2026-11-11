import CoreKit
import Foundation
@testable import Kite
import os

/// A project rail over fakes with sample projects in mixed states, for snapshots and layout checks: the snapshot
/// project (`SnapshotProject.root`, active, dirty, Claude running) then maple-web (dirty, terminal running), SwiftTerm
/// (clean), kite-site (terminal running), api-gateway (not a repository) and dotfiles.
@MainActor
struct ProjectRailFixture {
    static let others = ["maple-web", "SwiftTerm", "kite-site", "api-gateway", "dotfiles"].map {
        URL(filePath: "/Developer/\($0)", directoryHint: .isDirectory)
    }

    /// The branch of the snapshot project in the rail and the switcher; a render's workspace shows the same one in its
    /// header (`currentStatus`), so a render never names two branches for one project.
    static let currentBranch = "feature/project-rail"

    /// The snapshot project's version control status with `currentBranch` checked out (for the window beside the rail).
    static var currentStatus: GitRepositoryStatus {
        GitStatusFactory.status(head: .branch(name: currentBranch, oid: "1a2b3c4d5e6f"), root: SnapshotProject.root)
    }

    let source: FakeProjectRailSource
    let sleeper = FakeSleeper()
    /// The rail's recents (the project switcher's renders fill it).
    let opener = FakeProjectOpener()
    let rail: ProjectRailViewModel

    /// The rail's settings (expanded state, colour overrides).
    let settings: FakeSettingsStore

    /// `settings`: pre-filled to start expanded or with colour overrides (read when the rail is built).
    init(
        current: URL = SnapshotProject.root,
        projectCount: Int = 6,
        settings: FakeSettingsStore = FakeSettingsStore()
    ) {
        let urls = Array(([current] + Self.others).prefix(projectCount))
        let source = FakeProjectRailSource(urls)
        source.snapshots = [
            current: ProjectRailSnapshot(branch: Self.currentBranch, changedFileCount: 12),
            Self.others[0]: ProjectRailSnapshot(branch: "main", changedFileCount: 3),
            Self.others[1]: ProjectRailSnapshot(branch: "main", changedFileCount: 0),
            Self.others[2]: ProjectRailSnapshot(branch: "Detached at 1a2b3c4", changedFileCount: 0),
            Self.others[4]: ProjectRailSnapshot(branch: "main", changedFileCount: 1),
        ]
        source.activities = [
            current: [.running(processNames: ["claude"])],
            Self.others[0]: [.running(processNames: ["node"])],
            Self.others[2]: [.idle, .running(processNames: ["npm", "node"])],
        ]
        self.source = source
        self.settings = settings
        let sleeper = sleeper
        rail = ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: opener, settings: settings,
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailFixture"),
            sleep: { try await sleeper.sleep($0) }
        )
    }

    /// Runs one poll round so the terminal and Claude badges show.
    func pollOnce() async {
        rail.startPolling()
        _ = await Poll.until { (rail.poller?.roundCount ?? 0) >= 1 }
    }

    func stop() {
        rail.poller?.stop()
    }
}
