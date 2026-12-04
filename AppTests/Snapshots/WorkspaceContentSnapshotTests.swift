import AppKit
import CoreKit
@testable import Kite
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), step 37: the ordinary content of the real window, which the state-by-state
/// suites leave out. Kite Sky, Medium and Extra Large, light and dark. Files: `content-<shot>-<size>-<light|dark>.png`.
/// Fakes only; the terminal's text is the fixed Claude-like sample, drawn by real Kite terminal views that never start.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct WorkspaceContentSnapshotTests {
    enum Shot: String, CaseIterable, Sendable {
        /// `Packages/CoreKit` open in the tree, below the root.
        case tree
        /// A Swift file open in the editor.
        case file
        /// The terminal with text in it.
        case terminal
    }

    private static let tabTitles = ["claude — Kite", "zsh — Packages"]
    private static let swiftFile = SnapshotProject.root
        .appending(path: "App", directoryHint: .isDirectory)
        .appending(path: "WordCounter.swift", directoryHint: .notDirectory)

    @Test(.enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases)
    func content(_ shot: Shot) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let sizes: [UITextSize] = [.medium, .extraLarge]
        let matrix = RenderMatrix(suite: Self.self)
        for size in matrix.sizes(sizes) {
            for (name, appearance) in matrix.with(size: size, in: sizes).appearances() {
                try await render(shot, size, name, appearance, in: directory)
            }
        }
    }

    private func render(
        _ shot: Shot, _ size: UITextSize, _ name: String, _ appearance: NSAppearance.Name, in directory: URL
    ) async throws {
        let output = SampleTerminalOutput()
        var options = BranchSnapshotWindow.Options(size: size, appearance: appearance)
        options.sidebarTab = .files
        if shot == .terminal { // A real Kite terminal view with no text draws black: the other shots keep blank tabs.
            options.sessions = output.sessions(titles: Self.tabTitles)
        }
        let bytes = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        options.extraInfos = [
            Self.swiftFile: FileInfo(url: Self.swiftFile, isDirectory: false, size: bytes, modificationDate: nil),
        ]
        let window = try #require(await BranchSnapshotWindow(options))
        await SnapshotSessions.openTabs(Self.tabTitles.count, in: window.workspace.terminal)
        try await prepare(shot, window: window, output: output)
        try await SnapshotRenderer.render(
            window.window,
            name: "content-\(shot.rawValue)-\(size.rawValue)",
            appearance: name,
            in: directory,
            backdrop: shot == .terminal ? Self.backdrop(appearance) : nil,
            terminalViews: output.realSessions.compactMap { $0.view as? NSView }
        )
        await window.close()
    }

    private func prepare(
        _ shot: Shot, window: BranchSnapshotWindow, output: SampleTerminalOutput
    ) async throws {
        let workspace = window.workspace
        switch shot {
        case .tree:
            let node = try #require(workspace.tree.rows.first { $0.node.name == "CoreKit" }?.node)
            await workspace.tree.toggleExpansion(of: node)
        case .file:
            window.project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1)
            )
            await workspace.select(Self.swiftFile).value
            #expect(workspace.editorTabs.activeEditor?.document?.language == .swift)
        case .terminal:
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            output.feedSample(ClaudeCodeSampleOutput.sessionText)
        }
    }

    /// The terminal's background in `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground, theme: .kiteSky).cgColor
        }
        return color
    }
}
