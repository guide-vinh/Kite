import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 29B round 2: every row state and section, the merge state and
/// the
/// discard cards, in the real window at 1440 × 900. Light and dark; Kite Sky, Paper, Fern; Medium and Extra Large.
/// Files: `<shot>-<theme>-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct GitChangesSnapshotTests {
    /// One state of the panel.
    enum Shot: String, CaseIterable, Sendable {
        case sections, nothingStaged = "nothing-staged", merge, clean, long
        case hoverChange = "hover-change", hoverStaged = "hover-staged", hoverUntracked = "hover-untracked"
        case hoverConflicted = "hover-conflicted", hoverSubmodule = "hover-submodule", pressed
        case selectedFocused = "selected-focused", selectedUnfocused = "selected-unfocused"
        case selectedHover = "selected-hover", multiSelected = "multi-selected"
        case discardTracked = "discard-tracked", discardNoCounts = "discard-no-counts"
        case discardUntracked = "discard-untracked", discardMany = "discard-many", discardMixed = "discard-mixed"
        case discardManyScroll = "discard-many-scroll"
        case narrow, narrowHover = "narrow-hover", narrowHoverSubmodule = "narrow-hover-submodule"
    }

    private typealias Sample = GitChangesSample

    private static let themes: [ThemeID] = [.kiteSky, .paper, .fern]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]

    private func id(_ path: String, _ section: GitSectionKind) -> GitChangeRowID {
        GitChangeRowID(section: section, path: GitRepositoryPath(path))
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases)
    func panel(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    var options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    configure(&options, for: shot)
                    let window = try #require(await BranchSnapshotWindow(options))
                    await prepare(window, for: shot)
                    let file = "\(shot.rawValue)-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                    window.workspace.changes.cancelDiscard()
                    await window.close()
                }
            }
        }
    }

    /// G2 "This session": the filter chips, a notice for the late baseline and one for a large file, and the session's
    /// rows (read-only: no hover actions). Its own test so a targeted render (`GitChangesSnapshotTests/session()`)
    /// makes only its two variants. Files: `session-<theme>-<size>-<light|dark>.png`.
    @Test(.enabled(if: SnapshotRenderer.isEnabled))
    func session() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(Self.themes) {
            for size in matrix.sizes(Self.sizes) {
                for (name, appearance) in matrix.with(size: size, in: Self.sizes).appearances() {
                    var options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
                    options.sidebarTab = .changes
                    options.status = .success(Sample.all)
                    options.hoverRow = id(Self.sessionChanges.changes[0].path.displayString, .unstaged)
                    let window = try #require(await BranchSnapshotWindow(options))
                    try await showSession(in: window)
                    let file = "session-\(theme.rawValue)-\(size.rawValue)"
                    try await SnapshotRenderer.render(window.window, name: file, appearance: name, in: directory)
                    await window.close()
                }
            }
        }
    }

    private static let sessionChanges = GitSessionChanges(
        current: GitSnapshot(
            tree: FakeGitSnapshotService.tree("b"),
            excluded: [
                GitSnapshotExclusion(path: GitRepositoryPath("dist.zip"), reason: .tooLarge(bytes: 9_000_000)),
                GitSnapshotExclusion(path: GitRepositoryPath("vendor/engine/"), reason: .nestedRepository),
                GitSnapshotExclusion(path: GitRepositoryPath("build/large.o"), reason: .tooLarge(bytes: 6_000_000)),
            ]
        ),
        changes: [
            GitSessionChange(path: GitRepositoryPath(Sample.statusParser), kind: .modified),
            GitSessionChange(path: GitRepositoryPath("Packages/GitKit/Sources/SessionDiff.swift"), kind: .added),
            GitSessionChange(path: GitRepositoryPath(Sample.notes), kind: .deleted),
            GitSessionChange(
                path: GitRepositoryPath("docs/Review.md"), originalPath: GitRepositoryPath("docs/Draft.md"),
                kind: .renamed
            ),
        ]
    )

    /// The selected terminal tab gets a baseline taken after its agent started; Review Session Changes shows it.
    private func showSession(in window: BranchSnapshotWindow) async throws {
        let workspace = window.workspace
        await window.project.fixture.snapshots.setChanges(.success(Self.sessionChanges))
        #expect(await Poll.until { workspace.terminal.selectedTab != nil })
        let tab = try #require(workspace.terminal.selectedTab)
        let root = try #require(workspace.changes.presentation?.repositoryRoot)
        let now = ContinuousClock.now
        tab.sessionBaseline = .ready(AISessionBaseline(
            tree: FakeGitSnapshotService.tree("a"), excluded: [], folder: root, takenAfterStart: true,
            startedAt: now, takenAt: now
        ))
        workspace.reviewSessionChanges()
        await workspace.sessionChanges.waitUntilIdle()
        #expect(workspace.sessionChanges.rows.count == Self.sessionChanges.changes.count)
        #expect(workspace.sessionChanges.notices == [
            .filesExcluded(Self.sessionChanges.current.excluded), .takenAfterStart,
        ])
    }

    private func configure(_ options: inout BranchSnapshotWindow.Options, for shot: Shot) {
        options.sidebarTab = .changes
        options.status = .success(status(for: shot))
        switch shot {
        case .narrow: options.sidebarWidth = Layout.sidebarMinWidth
        case .narrowHover:
            options.sidebarWidth = Layout.sidebarMinWidth
            options.hoverRow = id(Sample.statusParser, .unstaged)
        case .narrowHoverSubmodule:
            options.sidebarWidth = Layout.sidebarMinWidth
            options.hoverRow = id("vendor/SwiftTerm", .unstaged)
        case .hoverChange, .selectedHover: options.hoverRow = id(Sample.statusParser, .unstaged)
        case .hoverStaged: options.hoverRow = id("App/New.swift", .staged)
        case .hoverUntracked: options.hoverRow = id(Sample.notes, .untracked)
        case .hoverConflicted: options.hoverRow = id(Sample.package, .conflicted)
        case .hoverSubmodule: options.hoverRow = id("vendor/SwiftTerm", .unstaged)
        case .pressed:
            options.hoverRow = id(Sample.statusParser, .unstaged)
            options.pressedAction = .stage
        default: break
        }
    }

    private func status(for shot: Shot) -> GitRepositoryStatus {
        switch shot {
        case .nothingStaged: Sample.nothingStaged
        case .merge, .hoverConflicted: Sample.merge
        case .clean: Sample.clean
        case .long, .discardManyScroll: Sample.long
        default: Sample.all
        }
    }

    private func prepare(_ window: BranchSnapshotWindow, for shot: Shot) async {
        let changes = window.workspace.changes
        await window.project.fixture.diff.setResult(.success(.diff(Sample.diff)))
        switch shot {
        case .selectedFocused, .selectedHover:
            await focusList(of: window)
            window.select([id(Sample.statusParser, .unstaged)])
        case .selectedUnfocused:
            window.select([id(Sample.statusParser, .unstaged)])
        case .multiSelected:
            await focusList(of: window)
            window.select([
                id(Sample.statusParser, .unstaged),
                id("docs/Old.md", .unstaged),
                id(Sample.notes, .untracked),
            ])
        case .discardTracked:
            await discard(paths: [(Sample.statusParser, .unstaged)], in: window)
        case .discardNoCounts:
            await window.project.fixture.diff.setResult(.success(.tooLarge))
            await discard(paths: [(Sample.statusParser, .unstaged)], in: window)
        case .discardUntracked:
            await discard(paths: [(Sample.notes, .untracked)], in: window)
        case .discardMany:
            let paths = [Sample.statusParser, "docs/Old.md", "Packages/Renamed.swift"]
            await discard(paths: paths.map { ($0, .unstaged) }, in: window)
        case .discardMixed:
            await discard(paths: [(Sample.statusParser, .unstaged), (Sample.notes, .untracked)], in: window)
        case .discardManyScroll:
            let rows = changes.presentation?.rows(in: .unstaged) ?? []
            changes.requestDiscard(rows)
        default:
            break
        }
    }

    private func focusList(of window: BranchSnapshotWindow) async {
        window.workspace.toggleToolWindow(.changes)
        _ = await Poll.until { window.workspace.toolWindows.focusedToolWindow == .changes }
    }

    private func discard(paths: [(String, GitSectionKind)], in window: BranchSnapshotWindow) async {
        let changes = window.workspace.changes
        let rows = paths.compactMap { path, section in
            changes.presentation?.rows(in: section).first { $0.path == path }
        }
        changes.requestDiscard(rows)
        await changes.waitUntilCountsLoad()
    }
}
