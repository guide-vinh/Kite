import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// HUNKS design renders (render mode only, `KITE_SNAPSHOT_DIR`; nothing in the app uses these prototypes yet): the
/// three hunk header layouts in the real diff tab (unified and split), Unstage Hunk on the staged side, the hunk
/// discard card, and the Changes panel entry point. Two variants each: Kite Sky Medium light in English, dark in
/// Vietnamese. Files: `hunks-<shot>-<light-en|dark-vi>.png`. Targeted: `HunkDesignSnapshotTests`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct HunkDesignSnapshotTests {
    struct Variant: Sendable {
        let name: String
        let appearance: NSAppearance.Name
        let locale: String
    }

    static let variants = [
        Variant(name: "light-en", appearance: .aqua, locale: "en"),
        Variant(name: "dark-vi", appearance: .darkAqua, locale: "vi"),
    ]

    private typealias Sample = DiffSnapshotSample
    private static let theme = ThemeID.kiteSky
    private static let size = UITextSize.medium
    private static let path = GitChangesSample.wordCounter

    @Test(.enabled(if: SnapshotRenderer.isRendering), arguments: HunkDesignOption.allCases)
    func header(_ option: HunkDesignOption) async throws {
        for style in DiffViewStyle.allCases {
            for variant in Self.variants {
                try await render("header-\(option.rawValue)-\(style.rawValue)", variant: variant) { window in
                    try await show(style: style, side: .unstaged, in: window)
                    try overlay(window, variant).addHeaderActions(
                        option, hunks: Sample.hunks, style: style, isStaged: false
                    )
                }
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func stagedSide() async throws {
        for variant in Self.variants {
            try await render("header-a-staged-unified", variant: variant) { window in
                try await show(style: .unified, side: .staged, in: window)
                try overlay(window, variant).addHeaderActions(
                    .trailingChips, hunks: Sample.hunks, style: .unified, isStaged: true
                )
            }
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func discardCard() async throws {
        for variant in Self.variants {
            try await render("discard-card", variant: variant) { window in
                try await show(style: .unified, side: .unstaged, in: window)
                let overlay = try overlay(window, variant)
                try overlay.addHeaderActions(.trailingChips, hunks: Sample.hunks, style: .unified, isStaged: false)
                try overlay.addDiscardCard(Sample.hunks[0], fileName: (Self.path as NSString).lastPathComponent)
            }
        }
    }

    /// The Changes panel: the file's row under the pointer opens its diff tab, whose hunks carry the actions.
    @Test(.enabled(if: SnapshotRenderer.isRendering))
    func changesEntry() async throws {
        for variant in Self.variants {
            let row = GitChangeRowID(section: .unstaged, path: GitRepositoryPath(Self.path))
            try await render("changes-entry", variant: variant, hoverRow: row) { window in
                try await show(style: .unified, side: .unstaged, in: window)
                try overlay(window, variant).addHeaderActions(
                    .trailingChips, hunks: Sample.hunks, style: .unified, isStaged: false
                )
            }
        }
    }

    private func render(
        _ shot: String,
        variant: Variant,
        hoverRow: GitChangeRowID? = nil,
        prepare: (BranchSnapshotWindow) async throws -> Void
    ) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        var options = BranchSnapshotWindow.Options(theme: Self.theme, size: Self.size, appearance: variant.appearance)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.localeIdentifier = variant.locale
        options.hoverRow = hoverRow
        let window = try #require(await BranchSnapshotWindow(options))
        try await prepare(window)
        let name = variant.appearance == .darkAqua ? "dark" : "light"
        try await SnapshotRenderer.render(
            window.window, name: "hunks-\(shot)", appearance: "\(name)-\(variant.locale)", in: directory
        )
        await window.close()
    }

    private func overlay(_ window: BranchSnapshotWindow, _ variant: Variant) throws -> HunkDesignOverlay {
        let fontSize = window.workspace.editorTabs.appearance.editorFontSize
        return HunkDesignOverlay(
            window: window.window, theme: Self.theme, scale: Self.size.scale,
            locale: Locale(identifier: variant.locale),
            metrics: DiffConfigurationMapping.metrics(scale: Self.size.scale, fontSize: fontSize)
        )
    }

    /// Opens the sample's diff tab on `side` in `style` and waits until it is laid out.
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
        try await Task.sleep(for: SnapshotRenderer.settleTime) // The columns get their frames before the overlay.
        window.window.layoutIfNeeded()
    }
}
