import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, render mode only), HUNKS: the hunk header chips of the real diff tab
/// (unified and split; a long heading in a narrow window, where the chips drop their titles and the heading is cut),
/// Unstage Hunk on the staged side, the hunk discard card, and the Changes panel entry. Two variants each: Kite Sky
/// Medium light in English, dark in Vietnamese. Files: `hunks-<shot>-<light-en|dark-vi>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct HunkActionsSnapshotTests {
    struct Variant: Sendable {
        let appearance: NSAppearance.Name
        let locale: String

        var name: String {
            "\(appearance == .darkAqua ? "dark" : "light")-\(locale)"
        }
    }

    static let variants = [Variant(appearance: .aqua, locale: "en"), Variant(appearance: .darkAqua, locale: "vi")]
    /// About the width of a small laptop window with the sidebar open.
    static let narrowSize = NSSize(width: 900, height: 700)

    private typealias Sample = DiffSnapshotSample
    private static let path = GitChangesSample.wordCounter

    @Test(.enabled(if: SnapshotRenderer.isRendering), arguments: DiffViewStyle.allCases)
    func header(_ style: DiffViewStyle) async throws {
        for variant in Self.variants {
            try await render("header-\(style.rawValue)", variant: variant) { window in
                try await show(style: style, side: .unstaged, in: window)
            }
            try await render("header-\(style.rawValue)-narrow", variant: variant, size: Self.narrowSize) { window in
                try await show(style: style, side: .unstaged, in: window)
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func stagedSide() async throws {
        for variant in Self.variants {
            try await render("header-staged-unified", variant: variant) { window in
                try await show(style: .unified, side: .staged, in: window)
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func discardCard() async throws {
        for variant in Self.variants {
            try await render("discard-card", variant: variant) { window in
                try await show(style: .unified, side: .unstaged, in: window)
                let request = GitDiffRequest(path: GitRepositoryPath(Self.path), source: .unstaged)
                let file = GitFileDiff(change: .modified, hunks: Sample.hunks)
                window.workspace.changes.requestHunkDiscard(GitHunkDiscardRequest(
                    selection: GitHunkSelection(request: request, file: file, hunk: Sample.hunks[0]),
                    fileName: (Self.path as NSString).lastPathComponent
                ))
            }
        }
    }

    /// The Changes panel: the file's row under the pointer; its diff tab, opened from it, carries the hunk chips.
    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func changesEntry() async throws {
        for variant in Self.variants {
            let row = GitChangeRowID(section: .unstaged, path: GitRepositoryPath(Self.path))
            try await render("changes-entry", variant: variant, hoverRow: row) { window in
                try await show(style: .unified, side: .unstaged, in: window)
            }
        }
    }

    private func render(
        _ shot: String,
        variant: Variant,
        size: NSSize? = nil,
        hoverRow: GitChangeRowID? = nil,
        prepare: (BranchSnapshotWindow) async throws -> Void
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        var options = BranchSnapshotWindow.Options(theme: .kiteSky, size: .medium, appearance: variant.appearance)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.localeIdentifier = variant.locale
        options.hoverRow = hoverRow
        options.contentSize = size
        let window = try #require(await BranchSnapshotWindow(options))
        try await prepare(window)
        try await SnapshotRenderer.render(
            window.window, name: "hunks-\(shot)", appearance: variant.name, in: directory
        )
        window.workspace.changes.cancelDiscard()
        await window.close()
    }

    /// Opens the sample's diff tab on `side` in `style` and waits until its chips are laid out.
    private func show(style: DiffViewStyle, side: DiffTabSide, in window: BranchSnapshotWindow) async throws {
        let fixture = window.project.fixture
        await fixture.diff.setResult(.success(.diff(GitFileDiff(change: .modified, hunks: Sample.hunks))))
        await fixture.diff.setSizes(GitDiffSizes(old: 1000, new: 1000))
        let url = SnapshotProject.root.appending(path: Self.path, directoryHint: .notDirectory)
        let tabs = window.workspace.editorTabs
        tabs.diffViewStyle = style
        let key = DiffTabKey(path: GitRepositoryPath(Self.path), side: side)
        await tabs.openDiff(key, url: url, repository: SnapshotProject.root, mode: .preview)
        await tabs.activeTab?.diff?.waitUntilIdle()
        #expect(await Poll.until { tabs.activeTab?.diff?.handle.hunkAccessories != nil })
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The columns lay out their chips.
    }
}
