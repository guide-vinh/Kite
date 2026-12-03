import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), Floating Glass piece B: the window of Fable's PNGs 01 / 02 (1440 × 900, rail,
/// three editor tab chips, the breadcrumb, two terminal pills, the sidebar header with the branch line and the
/// navigator with the Changes badge) as `fgB-window-<theme><variant>-<light|dark>.png`, glass, Reduce Transparency,
/// Transparency off, the path bar off, the sidebar hidden, the terminal hidden (piece E1); and the sidebar header in
/// every git state as `fgB-headers-<light|dark>.png`.
/// Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct FloatingGlassChipsSnapshotTests {
    private static let windowSize = NSSize(width: 1440, height: 900)
    private static let headerSize = NSSize(width: 300, height: 760)
    private static let sources = SnapshotProject.root.appending(
        path: "Packages/CoreKit/Sources",
        directoryHint: .isDirectory
    )
    private static let files = ["WordCounter.swift", "StatusParser.swift"].map {
        sources.appending(path: $0, directoryHint: .notDirectory)
    } + [SnapshotProject.selectedFile]

    private struct Variant {
        let suffix: String
        var reducesTransparency = false
        var usesTransparency = true
        var showsPathBar = true
        /// Tool windows hidden before the render (piece E1: the sidebar hidden, the terminal hidden).
        var hidden: [ToolWindow] = []
        /// Rendered as a window that is not key (piece E4: the inactive-window dimming).
        var isInactive = false
    }

    private static let variants = [
        Variant(suffix: ""),
        Variant(suffix: "-reduce-transparency", reducesTransparency: true),
        Variant(suffix: "-transparency-off", usesTransparency: false),
        Variant(suffix: "-no-path-bar", showsPathBar: false),
        Variant(suffix: "-sidebar-hidden", hidden: [.files]),
        Variant(suffix: "-terminal-hidden", hidden: [.terminal]),
        Variant(suffix: "-inactive", isInactive: true),
    ]

    private static var status: GitRepositoryStatus {
        GitStatusFactory.status(
            head: .branch(name: "feature/project-rail", oid: "0123456789abcdef"),
            aheadBehind: GitAheadBehind(ahead: 2, behind: 1),
            changes: [
                GitStatusFactory.change("Packages/CoreKit/Sources/WordCounter.swift", kind: .untracked),
                GitStatusFactory.change("Packages/CoreKit/Sources/StatusParser.swift", worktree: .modified),
                GitStatusFactory.change("project.yml", worktree: .modified),
            ],
            root: SnapshotProject.root
        )
    }

    private func openFiles(in project: SnapshotProject, workspace: WorkspaceViewModel) async {
        await project.fixture.lister.setChildren(
            Self.files.prefix(2).map { FileNodeFactory.file($0.lastPathComponent, in: Self.sources) }, of: Self.sources
        )
        for (index, file) in Self.files.enumerated() {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: file, fingerprint: FakeTextFileService.fingerprint(Int64(index))
            )
        }
        for file in Self.files {
            await workspace.editorTabs.open(file, mode: .permanent)
        }
        await workspace.editorTabs.open(Self.files[0], mode: .permanent) // The first tab is the active one.
    }

    private func render(_ theme: ThemeID, _ variant: Variant, in directory: URL) async throws {
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
            let output = SampleTerminalOutput()
            let infos = Dictionary(uniqueKeysWithValues: Self.files.map {
                ($0, FileInfo(url: $0, isDirectory: false, size: 512, modificationDate: nil))
            })
            let project = SnapshotProject(
                gitResult: .success(Self.status), sessions: output.sessions(titles: [
                    "claude — Kite",
                    "zsh — Packages",
                ]),
                extraInfos: infos
            )
            project.fixture.store.set(theme, for: AppSettings.appTheme)
            let workspace = try #require(await project.open())
            let rail = ProjectRailFixture(state: .repository(Self.status)) // As the window (brief 43 Peer 5 item 2).
            await rail.pollOnce()
            let content = ProjectWindowContent(viewModel: workspace)
                .environment(\.projectRail, rail.rail)
                .environment(\.palette, palette)
                .environment(\.reducesTransparency, variant.reducesTransparency)
                .environment(\.usesTransparency, variant.usesTransparency)
                .environment(\.showsPathBar, variant.showsPathBar)
                .environment(\.controlActiveState, variant.isInactive ? .inactive : .key)
                .tint(palette.accent)
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.windowSize)
            await project.expandPackages(in: workspace, nested: true)
            await SnapshotSessions.openTabs(2, in: workspace.terminal)
            await openFiles(in: project, workspace: workspace)
            _ = await Poll.until { workspace.branchLine != nil }
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(ClaudeCodeSampleOutput.sessionText)
            for toolWindow in variant.hidden {
                workspace.toolWindows.hide(toolWindow)
            }
            if !variant.hidden.isEmpty {
                try await Task.sleep(for: SnapshotRenderer.settleTime)
            }
            try await SnapshotRenderer.render(
                window, name: "fgB-window-\(theme.rawValue)\(variant.suffix)", appearance: appearanceName,
                in: directory,
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            rail.stop()
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func windows() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for variant in Self.variants {
            try await render(.kiteSky, variant, in: directory)
        }
        if RenderMatrix(suite: Self.self).themes([.kiteSky, .highContrast]).contains(.highContrast) {
            try await render(.highContrast, Self.variants[0], in: directory)
        }
    }

    /// The header and navigator for each git state the branch line handles.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func headersInEveryGitState() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let states: [(GitPanelState, SidebarTab, Int)] = [
            (.ready(GitStatusPresentation(status: Self.status)), .files, 3),
            (
                .ready(GitStatusPresentation(status: GitStatusFactory.status(head: .detached(oid: "1a2b3c4d5e")))),
                .changes,
                0
            ),
            (.ready(GitStatusPresentation(status: GitStatusFactory.status(head: .unborn(name: "main")))), .files, 12),
            (.ready(GitStatusPresentation(status: GitStatusFactory.status(
                aheadBehind: GitAheadBehind(ahead: 0, behind: 3), operation: .merging
            ))), .changes, 2),
            (.ready(GitStatusPresentation(status: GitStatusFactory.status(operation: .rebasing))), .files, 1),
            (.notARepository, .files, 0),
            (.loading, .files, 0),
        ]
        let workspace = WorkspaceFixture().makeWorkspace(project: SnapshotProject.root)
        for theme in RenderMatrix(suite: Self.self).themes([.kiteSky, .highContrast]) {
            let palette = Palette(theme: theme)
            for (appearanceName, appearance) in RenderMatrix(suite: Self.self).appearances() {
                let stack = VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(states.enumerated()), id: \.offset) { _, entry in
                        SidebarHeaderView(
                            projectName: "Kite",
                            branchLine: SidebarBranchLine(state: entry.0),
                            branchPopup: workspace.branchPopup,
                            toggleBranches: workspace.toggleBranches,
                            tree: workspace.tree
                        )
                        SidebarNavigatorView(selection: .constant(entry.1), changedFileCount: entry.2)
                    }
                    Spacer(minLength: 0)
                }
                .environment(\.titlebarGeometry, TitlebarGeometry(rowHeight: 0, leadingInset: 0))
                .environment(\.palette, palette)
                .tint(palette.accent)
                .background(ShellGlassBackground().environment(\.usesTransparency, false).environment(
                    \.palette,
                    palette
                ))
                let window = SnapshotRenderer.window(with: stack, appearance: appearance, size: Self.headerSize)
                try await Task.sleep(for: SnapshotRenderer.settleTime)
                try await SnapshotRenderer.render(
                    window, name: "fgB-headers-\(theme.rawValue)", appearance: appearanceName, in: directory
                )
                window.close()
            }
        }
    }
}
