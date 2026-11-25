import CoreKit
import Foundation
@testable import Kite
import Testing

/// G5-C, the rail's worktree groups (pure): linked worktrees right under their open main repository in its colour,
/// an orphan as its own marked tile, the drag rules (the group moves as one, a child is never a drag source and no drop
/// lands inside a group), the overflow with children (whole tiles; a child drawn away from its group is not joined),
/// at most two marks on a child tile (agent state first), and the accessibility value that carries the rest.
struct ProjectRailWorktreeTests {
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

    private func item(
        _ url: URL, changes: Int = 0, terminal: Bool = false, claude: ProjectClaudeActivity = .none,
        bell: Bool = false
    ) -> ProjectRailItem {
        ProjectRailItem(
            url: url, snapshot: ProjectRailSnapshot(branch: nil, changedFileCount: changes, hasBellMark: bell),
            terminal: ProjectTerminalStatus(isTerminalRunning: terminal, claude: claude)
        )
    }

    private func entries(_ urls: [URL]) -> [ProjectRailEntry] {
        ProjectRailArrangement.entries(urls.map { item($0) }, facts: { url in
            url == Self.atlas ? .notRepository : ProjectWorktreeFact(project: url, context: Self.context)
        }, key: \.path)
    }

    @Test func linkedWorktreesFollowTheirMainRepositoryInItsColour() {
        let drawn = entries([Self.harbor, Self.atlas, Self.session, Self.login])
        #expect(drawn.map(\.id) == [Self.harbor, Self.session, Self.login, Self.atlas])
        #expect(drawn.map(\.railIndex) == [0, 2, 3, 1])
        #expect(drawn.map(\.group) == [0, 0, 0, 1])
        #expect(drawn[0].role == .project)
        #expect(drawn[1].role == .child(.init(mainName: "harbor", branch: "ai-session-1")))
        #expect(drawn[2].role == .child(.init(mainName: "harbor", branch: "fix/login")))
        #expect(drawn[3].role == .project)
        let harborColour = ProjectAvatarColor(path: Self.harbor)
        #expect(drawn[1].item.avatar == harborColour && drawn[2].item.avatar == harborColour)
        #expect(drawn[3].item.avatar == ProjectAvatarColor(path: Self.atlas), "atlas keeps its own")
    }

    @Test func aWorktreeWithoutItsMainRepositoryIsItsOwnMarkedTile() {
        let drawn = entries([Self.atlas, Self.login])
        #expect(drawn.map(\.id) == [Self.atlas, Self.login])
        #expect(drawn[1].role == .worktree(.init(mainName: "harbor", branch: "fix/login")))
        #expect(drawn[1].item.avatar == ProjectAvatarColor(path: Self.login), "an orphan keeps its own colour")
        #expect(drawn[1].isDraggable)
        #expect(ProjectRailBadge.badges(for: drawn[1].item, role: drawn[1].role).map(\.kind) == [.worktree])
        #expect(ProjectRailEntry.joins(of: drawn) == [.none, .none])
    }

    @Test func theGroupMovesAsOneAndAChildCannotLeaveIt() {
        let drawn = entries([Self.harbor, Self.atlas, Self.session, Self.login])
        #expect(drawn.map(\.isDraggable) == [true, false, false, true], "only a group's top tile is dragged")
        // Every slot inside harbor's group lands after the group, before atlas (rail index 1).
        let slots = (0 ... drawn.count)
            .map { ProjectRailArrangement.railSlot(forEntrySlot: $0, entries: drawn, count: 4) }
        #expect(slots == [0, 1, 1, 1, 4])
        // harbor dragged after atlas: its worktrees come along.
        let moved = entries([Self.atlas, Self.session, Self.login, Self.harbor])
        #expect(moved.map(\.id) == [Self.atlas, Self.harbor, Self.session, Self.login])
    }

    @Test func theOverflowShowsWholeTilesAndJoinsOnlyAGroupsOwnTiles() {
        let drawn = entries([Self.harbor, Self.atlas, Self.session, Self.login])
        #expect(ProjectRailEntry.joins(of: drawn) == [.none, .parent, .sibling, .none])
        let split = ProjectRailOverflow(total: drawn.count, available: 100, top: 0, rowHeight: 40, gap: 4, bottom: 0)
        #expect(split.shownCount == 2 && split.hiddenCount == 2, "+2 counts the hidden child and atlas")
        let underParent = split.shownIndices(currentIndex: 2).map { drawn[$0] }
        #expect(underParent.map(\.id) == [Self.harbor, Self.login], "the current child takes the last place")
        #expect(ProjectRailEntry.joins(of: underParent) == [.none, .parent], "still under its own main repository")
        // atlas first: the current child lands under atlas, a stranger, and is not joined to it.
        let other = entries([Self.atlas, Self.harbor, Self.session, Self.login])
        let underStranger = split.shownIndices(currentIndex: 3).map { other[$0] }
        #expect(underStranger.map(\.id) == [Self.atlas, Self.login])
        #expect(ProjectRailEntry.joins(of: underStranger) == [.none, .none])
    }

    @Test func aChildTileShowsAtMostTwoMarksAgentStateFirst() {
        let child = ProjectRailEntry.Role.child(.init(mainName: "harbor", branch: "ai-session-1"))
        let kinds = { (item: ProjectRailItem) in ProjectRailBadge.badges(for: item, role: child).map(\.kind) }
        let busy = item(Self.session, changes: 2, terminal: true, claude: .running)
        #expect(kinds(busy) == [.claude, .dirty])
        #expect(kinds(item(Self.session, changes: 2, terminal: true, claude: .running, bell: true)) == [.claude, .bell])
        #expect(kinds(item(Self.session, changes: 2, terminal: true, bell: true)) == [.bell, .dirty])
        #expect(kinds(item(Self.session, changes: 2, terminal: true)) == [.dirty, .terminal])
        #expect(kinds(item(Self.session)).isEmpty)
        #expect(ProjectRailBadge.badges(for: busy).count == 3, "a full-size tile keeps all its marks")
    }

    @Test(arguments: ["en", "vi"])
    func theAccessibilityValueNamesTheWorktreeAndEveryStatus(language: String) throws {
        let busy = item(Self.session, changes: 2, terminal: true, claude: .running)
        let value = try ProjectRailAccessibility.value(
            for: busy, isCurrent: true, worktree: .init(mainName: "harbor", branch: "ai-session-1"),
            bundle: LocalizationBundle.bundle(for: language), locale: Locale(identifier: language)
        )
        let english = "current project, worktree of harbor, 2 uncommitted changes, terminal running, Claude running"
        if language == "en" {
            #expect(value == english)
        } else {
            #expect(value.contains("harbor") && value != english, "\(value)")
        }
    }
}
