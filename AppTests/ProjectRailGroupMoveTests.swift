import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// G5-C review: Move Up / Move Down on the grouped rail (context menu and VoiceOver). A group (harbor with its linked
/// worktrees) moves as one past the neighbouring tile or group, never swapping places with one of its own children;
/// a child tile has no move items at all; the announcement names the tile's new place as drawn.
@MainActor
struct ProjectRailGroupMoveTests {
    private static let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)
    private static let atlas = URL(filePath: "/Developer/atlas", directoryHint: .isDirectory)
    private static let session = URL(filePath: "/Developer/harbor-worktrees/ai-session-1", directoryHint: .isDirectory)
    private static let login = URL(filePath: "/Developer/harbor-worktrees/fix-login", directoryHint: .isDirectory)

    private static let context = GitWorktreeContext(
        mainWorktree: harbor, containerFolder: harbor.deletingLastPathComponent(), currentBranch: "main",
        isSubmodule: false, isBare: false, existingBranches: [], existingFolderNames: [], suggestedBranch: "",
        worktrees: [
            GitWorktree(path: harbor, head: nil, branch: "main", isMain: true),
            GitWorktree(path: session, head: nil, branch: "ai-session-1", isMain: false),
            GitWorktree(path: login, head: nil, branch: "fix/login", isMain: false),
        ]
    )

    private let source = FakeProjectRailSource([harbor, atlas, session, login])
    private let announcer = FakeProjectRailAnnouncer()

    private func makeViewModel() -> ProjectRailViewModel {
        ProjectRailViewModel(
            source: source, switcher: FakeProjectWindowSwitcher(), revealer: FakeFileRevealer(),
            pasteboard: FakePasteboardWriter(), opener: FakeProjectOpener(), settings: FakeSettingsStore(),
            announcer: announcer, logger: Logger(subsystem: "kite.tests", category: "ProjectRailGroupMoveTests")
        )
    }

    /// The rail as drawn for the source's current order (atlas is not a repository).
    private func drawn() -> [ProjectRailEntry] {
        let items = source.openProjectURLs.map { url in
            ProjectRailItem(
                url: url, snapshot: ProjectRailSnapshot(branch: nil, changedFileCount: 0),
                terminal: ProjectTerminalStatus(isTerminalRunning: false, claude: .none)
            )
        }
        return ProjectRailArrangement.entries(items, facts: { url in
            url == Self.atlas ? .notRepository : ProjectWorktreeFact(project: url, context: Self.context)
        }, key: \.path)
    }

    private var groups: [[URL]] {
        ProjectRailGroupMove.groups(of: drawn())
    }

    @Test func theGroupsAreTheTilesAsDrawn() {
        #expect(groups == [[Self.harbor, Self.session, Self.login], [Self.atlas]])
    }

    @Test func aGroupMovesAsOnePastTheNeighbouringTile() {
        let viewModel = makeViewModel()
        #expect(viewModel.move(Self.harbor, by: 1, in: groups))
        #expect(drawn().map(\.id) == [Self.atlas, Self.harbor, Self.session, Self.login])
        #expect(viewModel.move(Self.atlas, by: 1, in: groups), "atlas moves past the whole group")
        #expect(drawn().map(\.id) == [Self.harbor, Self.session, Self.login, Self.atlas])
        #expect(viewModel.move(Self.atlas, by: -1, in: groups))
        #expect(drawn().map(\.id) == [Self.atlas, Self.harbor, Self.session, Self.login])
        #expect(!viewModel.move(Self.atlas, by: -1, in: groups), "nothing above the first group")
        #expect(!viewModel.move(Self.harbor, by: 1, in: groups), "nothing below the last group")
    }

    /// The review's case: harbor's children right after it in rail order. Move Down used to swap harbor with its own
    /// child, so nothing visibly moved; now the group goes past atlas.
    @Test func moveDownNeverSwapsTheMainTileWithItsOwnChild() {
        source.openProjectURLs = [Self.harbor, Self.session, Self.login, Self.atlas]
        let viewModel = makeViewModel()
        #expect(viewModel.moveItems(for: Self.harbor, in: groups) == [
            ProjectRailMoveItem(direction: .up, isEnabled: false),
            ProjectRailMoveItem(direction: .down, isEnabled: true),
        ])
        #expect(viewModel.move(Self.harbor, by: 1, in: groups))
        #expect(drawn().map(\.id) == [Self.atlas, Self.harbor, Self.session, Self.login])
    }

    @Test func aChildHasNoMoveItemsAndMovesNothing() {
        let viewModel = makeViewModel()
        for child in [Self.session, Self.login] {
            #expect(viewModel.moveItems(for: child, in: groups).isEmpty, "\(child.lastPathComponent)")
            for offset in [-1, 1] {
                #expect(!viewModel.move(child, by: offset, in: groups))
                viewModel.accessibilityMove(child, by: offset, in: groups)
            }
        }
        #expect(source.moves.isEmpty && source.openProjectURLs == [Self.harbor, Self.atlas, Self.session, Self.login])
        #expect(announcer.announcements.isEmpty)
        #expect(viewModel.moveItems(for: Self.atlas, in: groups).map(\.isEnabled) == [true, false])
    }

    @Test func theAnnouncementNamesTheNewPlaceAsDrawn() {
        let viewModel = makeViewModel()
        viewModel.accessibilityMove(Self.atlas, by: -1, in: groups)
        #expect(drawn().map(\.id) == [Self.atlas, Self.harbor, Self.session, Self.login])
        viewModel.accessibilityMove(Self.harbor, by: -1, in: groups)
        #expect(drawn().map(\.id) == [Self.harbor, Self.session, Self.login, Self.atlas])
        #expect(announcer.announcements == [
            ProjectRailViewModel.moveAnnouncement(name: "atlas", position: 1),
            ProjectRailViewModel.moveAnnouncement(name: "harbor", position: 1),
        ])
        viewModel.accessibilityMove(Self.harbor, by: 1, in: groups)
        #expect(announcer.announcements.last == ProjectRailViewModel.moveAnnouncement(name: "harbor", position: 2))
    }
}
