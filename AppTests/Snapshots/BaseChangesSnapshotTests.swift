import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), G5-C: a linked worktree's Changes panel on "Against main" in the real
/// window, with the pull-down titled by the choice, the notice naming the base and its merge base, and the read-only
/// rows; Kite Sky Medium light and Extra Large dark. Files: `changes-against-main-<theme>-<size>-<appearance>`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct BaseChangesSnapshotTests {
    private static let themes: [ThemeID] = [.kiteSky]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]

    private static let changes = GitSessionChanges(
        current: GitSnapshot(tree: FakeGitSnapshotService.tree("b")),
        changes: [
            GitSessionChange(path: GitRepositoryPath("Sources/Login/LoginView.swift"), kind: .modified),
            GitSessionChange(path: GitRepositoryPath("Sources/Login/LoginModel.swift"), kind: .added),
            GitSessionChange(path: GitRepositoryPath("Tests/LoginTests.swift"), kind: .added),
            GitSessionChange(
                path: GitRepositoryPath("docs/login.md"), originalPath: GitRepositoryPath("docs/sign-in.md"),
                kind: .renamed
            ),
        ]
    )

    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func againstMain() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        let base = try GitWorktreeBase(
            branch: "main", mergeBase: GitCommitID(hex: "1a2b3c4d" + String(repeating: "e", count: 32)),
            tree: FakeGitSnapshotService.tree("c")
        )
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    var options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    options.sidebarTab = .changes
                    options.worktreeBase = base
                    let window = try #require(await BranchSnapshotWindow(options))
                    await window.project.fixture.snapshots.setChanges(.success(Self.changes))
                    await window.workspace.baseChanges.waitUntilIdle()
                    window.workspace.sessionChanges.select(.base)
                    await window.workspace.baseChanges.waitUntilIdle()
                    #expect(window.workspace.baseChanges.rows.count == Self.changes.changes.count)
                    let file = "changes-against-main-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                    await window.close()
                }
            }
        }
    }
}
