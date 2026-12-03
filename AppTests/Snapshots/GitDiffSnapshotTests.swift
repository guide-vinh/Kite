import AppKit
import CoreKit
import EditorKit
@testable import Kite
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`), brief 29B round 4: the diff tab in the real window. Light and dark;
/// Medium and Extra Large; all six themes for the unified diff, Kite Sky, Paper and Fern for the rest. Files:
/// `<shot>-<theme>-<size>-<light|dark>.png`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct GitDiffSnapshotTests {
    enum Shot: String, CaseIterable, Sendable {
        case split, splitConflict = "split-conflict", longLine = "long-line", longLineSplit = "long-line-split"
        case hunkPosition = "hunk-position", hunkPositionSplit = "hunk-position-split"
        case binary, large, largeGeneric = "large-generic", renamed, renamedOnly = "renamed-only"
        case mode, modeReverse = "mode-reverse", modeContent = "mode-content", conflict, deleted, untracked
        case empty, failed, staged, narrow, find, findSplit = "find-split"
        /// The current match in the right column, one step past the first: left-column matches stay highlighted.
        case findSplitActiveRight = "find-split-active-right"
    }

    private typealias Sample = DiffSnapshotSample

    private static let themes: [ThemeID] = [.kiteSky, .paper, .fern]
    private static let sizes: [UITextSize] = [.medium, .extraLarge]
    private static var matrix: RenderMatrix {
        RenderMatrix(suite: GitDiffSnapshotTests.self)
    }

    private static let path = GitChangesSample.wordCounter
    /// Typed into the find bar, so the shot does not show the machine's find pasteboard. The bar writes it there: run
    /// these shots with the old value saved around them.
    private static let findText = "count"

    private func window(
        theme: ThemeID, size: UITextSize, appearance: NSAppearance.Name, narrow: Bool = false, locale: String = "en"
    ) async throws -> BranchSnapshotWindow {
        var options = BranchSnapshotWindow.Options(theme: theme, size: size, appearance: appearance)
        options.sidebarTab = .changes
        options.status = .success(GitChangesSample.all)
        options.localeIdentifier = locale
        if narrow {
            options.contentSize = NSSize(
                width: size.scale.length(Layout.windowMinWidth), height: size.scale.length(Layout.windowMinHeight)
            )
        }
        return try #require(await BranchSnapshotWindow(options))
    }

    private func modified(_ hunks: [GitDiffHunk], change: GitDiffChange = .modified) -> GitDiffResult {
        .diff(GitFileDiff(change: change, hunks: hunks))
    }

    private func result(for shot: Shot?) -> Result<GitDiffResult, GitError> {
        switch shot {
        case .longLine, .longLineSplit: .success(modified(Sample.longLine))
        case .hunkPosition, .hunkPositionSplit: .success(modified(Sample.manyHunks))
        case .binary: .success(.diff(GitFileDiff(change: .modified, isBinary: true)))
        case .large: .success(modified(Sample.hunks))
        case .largeGeneric: .success(.tooLarge)
        case .renamed: .success(.diff(GitFileDiff(change: .renamed, similarity: 96, hunks: Sample.hunks)))
        case .renamedOnly: .success(.diff(GitFileDiff(change: .renamed, similarity: 100)))
        case .mode: .success(.diff(GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755")))
        case .modeReverse: .success(.diff(GitFileDiff(change: .modified, oldMode: "100755", newMode: "100644")))
        case .modeContent:
            .success(.diff(GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755", hunks: Sample.hunks)))
        case .deleted: .success(.diff(GitFileDiff(change: .deleted, oldMode: "100644", hunks: Sample.whole(.deletion))))
        case .untracked: .success(.diff(GitFileDiff(change: .added, newMode: "100644", hunks: Sample.whole(.addition))))
        case .empty: .success(.noChanges)
        case .failed: .failure(.notARepository)
        default: .success(modified(Sample.hunks))
        }
    }

    private func sizes(for shot: Shot?) -> GitDiffSizes {
        switch shot {
        case .binary: GitDiffSizes(old: 24 * 1024, new: 26 * 1024)
        case .large: GitDiffSizes(old: 4_400_000, new: 4_404_000)
        default: GitDiffSizes(old: 1000, new: 1000)
        }
    }

    private func side(for shot: Shot?) -> DiffTabSide {
        switch shot {
        case .conflict, .splitConflict: .conflicted
        case .untracked: .untracked
        case .staged, .renamed, .renamedOnly: .staged
        default: .unstaged
        }
    }

    /// Opens the shot's diff tab in `window` and waits for it.
    private func show(_ shot: Shot?, in window: BranchSnapshotWindow) async throws {
        let fixture = window.project.fixture
        await fixture.diff.setResult(result(for: shot))
        await fixture.diff.setSizes(sizes(for: shot))
        let root = SnapshotProject.root
        let url = root.appending(path: Self.path, directoryHint: .notDirectory)
        fixture.textFiles.setText(Sample.conflict, at: url, fingerprint: FakeTextFileService.fingerprint(1))
        let tabs = window.workspace.editorTabs
        tabs.diffViewStyle = [
            .split,
            .splitConflict,
            .longLineSplit,
            .hunkPositionSplit,
            .findSplit,
            .findSplitActiveRight,
        ]
        .contains(shot) ? .split : .unified
        let original = shot == .renamed || shot == .renamedOnly ? GitRepositoryPath("Packages/EditorKit/Old.swift") :
            nil
        let key = DiffTabKey(path: GitRepositoryPath(Self.path), originalPath: original, side: side(for: shot))
        await tabs.openDiff(key, url: url, repository: root, mode: .preview)
        await tabs.activeTab?.diff?.waitUntilIdle()
        if shot == .find || shot == .findSplit || shot == .findSplitActiveRight {
            window.window.orderFront(nil) // The bar opens only on a window on screen.
            try await Task.sleep(for: .milliseconds(200)) // The view lays out before it can show the bar.
            tabs.activeTab?.diff?.handle.perform(.showFindInterface)
            try await Task.sleep(for: DiffHostedWindow.barOpening)
            try await DiffHostedWindow.typeKeys(Self.findText, in: window.window)
            _ = await Poll.until { (tabs.activeTab?.diff?.handle.findMatchCount ?? 0) > 0 }
            if shot == .findSplitActiveRight {
                tabs.activeTab?.diff?.handle.perform(.nextMatch)
                try await Task.sleep(for: .milliseconds(200)) // The finder moves to the next match on its next turn.
            }
        }
        if shot == .hunkPosition || shot == .hunkPositionSplit {
            try await Task.sleep(for: .milliseconds(200)) // The view lays out before it can scroll.
            for _ in 0 ..< 4 {
                tabs.activeTab?.diff?.handle.goToHunk(.next)
            }
        }
    }

    private func render(
        _ shot: Shot?, name: String, theme: ThemeID, size: UITextSize, in directory: URL, locale: String = "en"
    ) async throws {
        for (appearanceName, appearance) in Self.matrix.with(size: size, in: Self.sizes).appearances() {
            let window = try await window(
                theme: theme, size: size, appearance: appearance, narrow: shot == .narrow, locale: locale
            )
            try await show(shot, in: window)
            let file = "\(name)-\(theme.rawValue)-\(size.rawValue)"
            try await SnapshotRenderer.render(window.window, name: file, appearance: appearanceName, in: directory)
            await window.close()
        }
    }

    /// The unified diff in every theme.
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: RenderMatrix(suite: GitDiffSnapshotTests.self).themes(ThemeID.allCases)
    )
    func unified(theme: ThemeID) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for size in Self.matrix.sizes(Self.sizes) {
            try await render(nil, name: "unified", theme: theme, size: size, in: directory)
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases)
    func state(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for theme in Self.matrix.themes(Self.themes) {
            for size in Self.matrix.sizes(Self.sizes) {
                try await render(shot, name: shot.rawValue, theme: theme, size: size, in: directory)
            }
        }
    }

    /// Vietnamese: run with `-testLanguage vi` so `String(localized:)` and the window's `Text`s agree.
    @Test(
        .enabled(if: SnapshotRenderer.isEnabled),
        arguments: [nil, Shot.binary, .large, .largeGeneric, .mode, .conflict]
    )
    func vietnamese(_ shot: Shot?) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for size in Self.matrix.sizes(Self.sizes) { // Kite Sky and Vietnamese only: both sizes kept.
            let name = "vi-\(shot?.rawValue ?? "unified")"
            try await render(shot, name: name, theme: .kiteSky, size: size, in: directory, locale: "vi")
        }
    }
}
