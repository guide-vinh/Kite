import CoreKit
import Foundation
@testable import Kite
import os

/// A rail with worktrees for G5-C (fakes only, invented names): the main repository harbor on `main`, an unrelated
/// project atlas, and two linked worktrees of harbor, ai-session-1 (current: Claude running, 2 changed files) and
/// fix/login (terminal running), in that rail order, so the rail visibly regroups them. The worktree facts come from a
/// fake worktree service, read as the app reads them (`ProjectWorktreeFacts.refresh`).
@MainActor
struct ProjectRailWorktreeFixture {
    static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    static let atlas = URL(filePath: "/Developer/atlas", directoryHint: .isDirectory)
    static let container = URL(filePath: "/Developer/harbor-worktrees", directoryHint: .isDirectory)
    static let session = container.appending(path: "ai-session-1", directoryHint: .isDirectory)
    static let login = container.appending(path: "fix-login", directoryHint: .isDirectory)

    let source: FakeProjectRailSource
    let rail: ProjectRailViewModel
    let actions: WorktreeActions
    let service = FakeWorktreeService(context: .success(Self.context()))
    /// Records the switches a click on a tile makes.
    let switcher = FakeProjectWindowSwitcher()
    private let sleeper = FakeSleeper()

    init(expanded: Bool) {
        let source = FakeProjectRailSource([Self.harbor, Self.atlas, Self.session, Self.login])
        source.snapshots = [
            Self.harbor: ProjectRailSnapshot(branch: "main", changedFileCount: 0),
            Self.atlas: ProjectRailSnapshot(branch: "main", changedFileCount: 0, hasBellMark: true),
            Self.session: ProjectRailSnapshot(branch: "ai-session-1", changedFileCount: 2),
            Self.login: ProjectRailSnapshot(branch: "fix/login", changedFileCount: 0),
        ]
        source.activities = [
            Self.session: [.running(processNames: ["claude"])],
            Self.login: [.running(processNames: ["npm", "node"])],
        ]
        self.source = source
        let settings = FakeSettingsStore()
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
        let sleeper = sleeper
        rail = ProjectRailViewModel(
            source: source, switcher: switcher, revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: settings,
            announcer: FakeProjectRailAnnouncer(),
            logger: Logger(subsystem: "kite.tests", category: "ProjectRailWorktreeFixture"),
            sleep: { try await sleeper.sleep($0) }
        )
        actions = Self.actions(service: service)
    }

    /// Reads every project's worktree fact (harbor's repository for its three folders, atlas not a repository) and
    /// runs one poll round, so the badges show.
    func load() async {
        let facts = actions.facts
        await facts.refresh([Self.harbor, Self.session, Self.login])
        await service.script(context: .failure(.notARepository))
        await facts.refresh(Self.atlas)
        rail.startPolling()
        _ = await Poll.until { (rail.poller?.roundCount ?? 0) >= 1 }
    }

    func stop() {
        rail.poller?.stop()
    }

    static func context() -> GitWorktreeContext {
        GitWorktreeContext(
            mainWorktree: harbor, containerFolder: container, currentBranch: "main", isSubmodule: false,
            isBare: false, existingBranches: ["main", "ai-session-1", "fix/login"], existingFolderNames: [],
            suggestedBranch: "ai-session-2",
            worktrees: [
                GitWorktree(path: harbor, head: nil, branch: "main", isMain: true),
                GitWorktree(path: session, head: nil, branch: "ai-session-1", isMain: false),
                GitWorktree(path: login, head: nil, branch: "fix/login", isMain: false),
            ]
        )
    }

    /// The app's worktree actions over one fake service (the facts read it; nothing is added or removed here).
    private static func actions(service: FakeWorktreeService) -> WorktreeActions {
        let logger = Logger(subsystem: "kite.tests", category: "ProjectRailWorktreeFixture")
        let facts = ProjectWorktreeFacts(service: { service }, logger: logger)
        let launcher = WorktreeSessionLauncher(.init(
            service: { service }, opener: FakeProjectFolderOpener(), placeFromSystem: { _ in },
            startSession: { _ in true }, showNotice: { _, _ in }, worktreesChanged: { _ in }, logger: logger
        ))
        let removal = WorktreeRemovalViewModel(.init(
            service: { service }, closeProject: { _ in .closed }, report: { _, _ in }, forgetRecent: { _ in },
            worktreesChanged: { _, _ in }, logger: logger
        ))
        return WorktreeActions(facts: facts, launcher: launcher, removal: removal) { _ in nil }
    }
}
