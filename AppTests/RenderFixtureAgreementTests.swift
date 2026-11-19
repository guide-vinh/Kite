import AppKit
import CoreKit
@testable import Kite
import Testing

/// Render fixtures show what the app would show (brief 43 Peer 6): a window fixture's pills drop the tab's own
/// "zsh — " prefix, and the terminal sample's prompt and `git status -s` agree with the window's status.
@MainActor
struct RenderFixtureAgreementTests {
    /// The window fixture's environment names the shell `zsh`, so its pills read as in the app (item 1: renders showed
    /// "zsh — Kite"). The tabs' views are real views of each engine (TE-MIG-03).
    @Test(arguments: TerminalEngineChoice.allCases)
    func windowFixturePillsShowTheDisplayTitle(engine: TerminalEngineChoice) async throws {
        let output = SampleTerminalOutput(engine: engine)
        let project = SnapshotProject(
            gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
            sessions: output.sessions(titles: SnapshotSessions.threeTabTitles)
        )
        let workspace = try #require(await project.open())
        let window = SnapshotRenderer.window(with: ProjectWindowContent(viewModel: workspace), appearance: .aqua)
        await SnapshotSessions.openTabs(SnapshotSessions.threeTabTitles.count, in: workspace.terminal)
        #expect(workspace.terminal.tabs.map(\.displayTitle) == ["Kite", "Packages", "zsh"])
        #expect(workspace.terminal.tabs.map(\.title) == SnapshotSessions.threeTabTitles) // Tooltips keep the full one.
        workspace.terminal.terminateAll()
        await project.close()
        window.close()
    }

    @Test func promptLabelFollowsTheStatus() {
        let root = SnapshotProject.root
        #expect(SampleGitStatusText.promptLabel(for: GitStatusFactory.status(root: root)) == "(main)")
        let tracking = GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 2, behind: 1), root: root)
        #expect(SampleGitStatusText.promptLabel(for: tracking) == "(main ↑2 ↓1)")
        let even = GitStatusFactory.status(aheadBehind: GitAheadBehind(ahead: 0, behind: 0), root: root)
        #expect(SampleGitStatusText.promptLabel(for: even) == "(main)")
        let detached = GitStatusFactory.status(head: .detached(oid: "1a2b3c4d5e6f"), operation: .rebasing, root: root)
        #expect(SampleGitStatusText.promptLabel(for: detached) == "(1a2b3c4|REBASE)")
        #expect(SampleGitStatusText.promptLabel(for: SnapshotChanges.status(root: root)) == "(main ↑2 ↓1|MERGING)")
    }

    @Test func shortListingFollowsTheChanges() {
        let lines = SampleGitStatusText.shortLines(for: SnapshotChanges.status(root: SnapshotProject.root))
        let texts = lines.map { $0.index + $0.worktree + " " + $0.path }
        #expect(texts == [
            "A  App/Views/Badge.swift",
            "M  App/Views/Sidebar.swift",
            "R  App/Log.swift -> App/Logger.swift",
            "C  App/Original.swift -> App/Copy.swift",
            " M Packages/GitKit/GitStatus.swift",
            " D App/Views/OldTree.swift",
            " T README.md",
            "?? docs/DECISIONS.md",
            "UU project.yml",
        ])
        #expect(SampleGitStatusText.shortLines(for: GitStatusFactory.status()).isEmpty)
    }

    /// The `mw-*` / `fs-workspace-*` window (main, clean, no upstream): no ahead count and no change line in the
    /// sample.
    @Test func sampleForACleanWindowListsNoChanges() {
        let text = SampleTerminalOutput.sample(matching: GitStatusFactory.status(root: SnapshotProject.root))
        let lines = text.components(separatedBy: "\r\n")
        #expect(lines.first?.contains("(main)") == true)
        #expect(!text.contains("↑"))
        #expect(lines.dropFirst().first == "% ls") // `git status -s` printed nothing.
    }

    /// The rail window: its 12 modified files, one line each.
    @Test func sampleForTheRailWindowListsItsChanges() {
        let text = SampleTerminalOutput.sample(matching: ProjectRailFixture.currentStatus)
        #expect(text.contains("(\(ProjectRailFixture.currentBranch))"))
        let changeLines = text.components(separatedBy: "\r\n").filter { $0.contains("Packages/GitKit/Sources/Change") }
        #expect(changeLines.count == ProjectRailFixture.currentChangedFileCount)
    }
}
