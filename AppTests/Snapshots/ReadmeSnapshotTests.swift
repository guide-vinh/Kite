import AppKit
import CoreKit
@testable import Kite
import os
import SwiftUI
@testable import TerminalKit
import TerminalUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`) for the public README (brief RELREADME), Kite Sky, Medium, English, light and
/// dark, `readme-<shot>-<light|dark>.png`:
/// - `hero`: the Quillnote project window (`WebsiteSnapshotWindow`) with Changes in the sidebar, the diff of
///   `NoteStore.swift` open, and three agent tabs below: Claude Code finished (selected), Codex needs you, Claude Code
///   working;
/// - `terminal`: the same window with the terminal maximized, the agent asking before it runs a command;
/// - `board`: the AI Sessions board over a project window (`SessionsBoardFixture`), the third row selected;
/// - `viewer`: the image viewer pane over a terminal that printed three image paths, on the second image.
/// Fakes and unstarted terminal views only; every agent text is invented (`ReadmeSnapshotSample`).
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct ReadmeSnapshotTests {
    private typealias Sample = ReadmeSnapshotSample

    private static let heroPanelHeight: Double = 430
    private static let boardMoves = 2
    /// The maximized terminal's window: as wide as the hero, short enough that the transcript fills it.
    private static let terminalWindowSize = NSSize(width: 1440, height: 620)
    /// Small enough that the card covers the empty editor's text (the audit's contrast check would find it dimmed).
    private static let boardWindowSize = NSSize(width: 1100, height: 760)
    private static let viewerWindowSize = NSSize(width: 1100, height: 520)
    private static let mockImageSize = CGSize(width: 1280, height: 800)
    private static let mockFileSize: Int64 = 186_000
    private static let logger = Logger(subsystem: "kite.tests", category: "ReadmeSnapshotTests")

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func hero() async throws {
        try await renderWindow(name: "readme-hero", maximized: false)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func terminal() async throws {
        try await renderWindow(name: "readme-terminal", maximized: true)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func board() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let base = FileManager.default.temporaryDirectory
            .appending(path: "kite-readme-board-" + UUID().uuidString, directoryHint: .isDirectory)
        let project = base.appending(path: "harbor", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: project, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: base) } // Test cleanup; a leftover harms nothing.
        for (name, appearance) in SnapshotRenderer.appearances {
            let fixture = WorkspaceFixture(gitResult: .success(GitStatusFactory.status(root: project)))
            let board = SessionsBoardFixture().board
            let workspace = fixture.makeWorkspace(project: project)
            await workspace.environmentLoader.load()
            Task { await workspace.start() } // Reads the git status; ends when the workspace closes.
            #expect(await Poll.until { workspace.branchLine != nil })
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace)
                    .appTheme(TextSizeSnapshotTests.theme(.medium, store: fixture.store))
                    .environment(\.sessionsBoard, board)
                    .environment(\.locale, Locale(identifier: "en")),
                appearance: appearance, size: Self.boardWindowSize
            )
            let rows = board.rows
            workspace.sessionsBoardCard.toggle(rows: rows)
            for _ in 0 ..< Self.boardMoves {
                workspace.sessionsBoardCard.move(.down, in: rows)
            }
            try await SnapshotRenderer.render(window, name: "readme-board", appearance: name, in: directory)
            window.close()
            workspace.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func viewer() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let project = FileManager.default.temporaryDirectory
            .appending(path: "kite-readme-viewer-\(UUID().uuidString)", directoryHint: .isDirectory)
        try FileManager.default.createDirectory(
            at: project.appending(path: "renders"), withIntermediateDirectories: true
        )
        defer { try? FileManager.default.removeItem(at: project) } // Test cleanup; a leftover harms nothing.
        let files = Sample.viewerFiles.map { project.appending(path: "renders/\($0)") }
        for (name, appearance) in SnapshotRenderer.appearances {
            let session = try Self.session(project: project, appearance: appearance)
            let view = session.gridView
            let viewer = try await Self.viewer(files: files)
            let paneWidth = TerminalImageViewerPane<EmptyView>.width(
                in: Self.viewerWindowSize.width, minimum: UITextSize.medium.scale.length(
                    Layout.terminalImageViewerMinWidth
                )
            )
            let content = TerminalImageViewerPane(viewer: viewer) {
                HStack(spacing: 0) {
                    TerminalHostView(
                        hostedView: view,
                        isSelected: true,
                        mayTakeFocus: { false },
                        onFocusChange: { _ in }
                    )
                    .padding(.vertical, Layout.terminalContentVerticalPadding)
                    .padding(.horizontal, Layout.terminalContentHorizontalPadding)
                    .frame(width: Self.viewerWindowSize.width - paneWidth)
                    Spacer(minLength: 0)
                }
            }
            .environment(\.palette, Palette(theme: .kiteSky))
            .environment(\.uiScale, UITextSize.medium.scale)
            .environment(\.locale, Locale(identifier: "en"))
            .background(Color(nsColor: .textBackgroundColor))
            let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.viewerWindowSize)
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            session.engine.feed(Array(Sample.viewerText.utf8))
            view.renderNextFrame()
            try await SnapshotRenderer.render(
                window, name: "readme-viewer", appearance: name, in: directory, terminalViews: [view]
            )
            window.close()
        }
    }

    // MARK: Project window

    private func renderWindow(name: String, maximized: Bool) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        for (appearanceName, appearance) in SnapshotRenderer.appearances {
            let output = SampleTerminalOutput()
            let sessions = output.sessions(titles: Sample.tabTitles)
            let icons = await ProjectIconRenderFixture.store(
                opaque: WebsiteSnapshotWindow.root, transparent: WebsiteSnapshotWindow.neighbours[1],
                others: WebsiteSnapshotWindow.neighbours
            )
            let window = try #require(await WebsiteSnapshotWindow(
                appearance: appearance, sessions: sessions, sidebarTab: .changes,
                bottomPanelHeight: Self.heroPanelHeight,
                size: maximized ? Self.terminalWindowSize : BranchSnapshotWindow.windowSize, projectIcons: icons
            ))
            let terminal = window.workspace.terminal
            await SnapshotSessions.openTabs(sessions.count, in: terminal)
            Self.markAgents(in: terminal, sessions: sessions)
            if maximized {
                window.workspace.toggleTerminalMaximized()
                #expect(window.workspace.toolWindows.isTerminalMaximized)
            } else {
                try await Self.openDiff(in: window)
            }
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(maximized ? Sample.askingText : Sample.finishedText)
            try await SnapshotRenderer.render(
                window.window, name: name, appearance: appearanceName, in: directory,
                backdrop: Self.backdrop(appearance),
                terminalViews: output.realSessions.compactMap { $0.view as? NSView }
            )
            await window.close()
        }
    }

    /// Claude Code on the first and third tab, Codex on the second; the Codex tab needs you, the third works (a known
    /// percentage: the ring is drawn still).
    private static func markAgents(in terminal: TerminalTabsViewModel, sessions: [FakeTerminalSession]) {
        terminal.claudeTabIDs = Set(Sample.claudeTabs.map { terminal.tabs[$0].id })
        terminal.codexTabIDs = [terminal.tabs[Sample.codexTab].id]
        terminal.select(id: terminal.tabs[0].id)
        sessions[Sample.codexTab].simulateAgentSignal(.attention(TerminalAgentMessage(title: nil, body: "Approve?")))
        sessions[2].simulateAgentSignal(.progress(.set(percent: 40)))
    }

    static func openDiff(in window: WebsiteSnapshotWindow) async throws {
        let fixture = window.fixture
        await fixture.diff.setResult(.success(.diff(GitFileDiff(change: .modified, hunks: Sample.hunks))))
        await fixture.diff.setSizes(GitDiffSizes(old: 1000, new: 1000))
        let url = WebsiteSnapshotWindow.root.appending(path: Sample.changedPath, directoryHint: .notDirectory)
        fixture.textFiles.setText(
            WebsiteSnapshotSample.swiftSource, at: url, fingerprint: FakeTextFileService.fingerprint(1)
        )
        let tabs = window.workspace.editorTabs
        tabs.diffViewStyle = .unified
        let key = DiffTabKey(path: GitRepositoryPath(Sample.changedPath), originalPath: nil, side: .unstaged)
        await tabs.openDiff(key, url: url, repository: WebsiteSnapshotWindow.root, mode: .permanent)
        await tabs.activeTab?.diff?.waitUntilIdle()
    }

    /// The terminal's background in `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        }
        return color
    }

    // MARK: Image viewer

    private static func session(project: URL, appearance: NSAppearance.Name) throws -> KiteTerminalSession {
        let theme = try KiteTheme.terminalTheme(for: .kiteSky, appearance: #require(NSAppearance(named: appearance)))
        let configuration = TerminalConfiguration(
            workingDirectory: project,
            shellEnvironment: ShellEnvironment(
                shell: project.appending(path: "zsh", directoryHint: .notDirectory), variables: [:],
                source: .loginShell
            ),
            fontName: "Menlo", fontSize: 13, theme: theme, projectRoot: project
        )
        return KiteTerminalSession(
            configuration: configuration, options: .default, logger: logger, locale: Locale(identifier: "en_US")
        )
    }

    /// The viewer on the second of the three images, each a drawn note list (`ReadmeMockScreen`).
    private static func viewer(files: [URL]) async throws -> TerminalImageViewerViewModel {
        let images = FakeImageFileLoader()
        for (index, file) in files.enumerated() {
            let image = try #require(ReadmeMockScreen.image(dark: index == 1, size: mockImageSize))
            images.setResult(.image(DecodedImage(image: image, fileSize: mockFileSize)), for: file)
        }
        let viewer = TerminalImageViewerViewModel(
            images: images, fingerprint: { _ in nil }, quickLook: InertQuickLookPresenter(),
            reloadInterval: .seconds(3600), logger: logger
        )
        viewer.show(files, at: 1)
        await viewer.loadTask?.value
        return viewer
    }
}
