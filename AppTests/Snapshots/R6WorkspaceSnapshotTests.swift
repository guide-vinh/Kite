import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in evidence (`KITE_SNAPSHOT_DIR`), UI round 6: the workspace with a Swift file open in the editor AND the
/// Claude-like terminal sample, for every theme in light and dark (`r6ws-<themeID>-<light|dark>.png`). Real Kite terminal
/// views are drawn from their own capture (`terminalViews:`). Fakes only.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct R6WorkspaceSnapshotTests {
    private static let tabTitles = ["claude — Kite", "zsh — Packages"]
    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let swiftFile = app.appending(path: "WordCounter.swift", directoryHint: .notDirectory)

    /// `theme`'s terminal background in `appearance` (see `SnapshotRenderer.render(backdrop:)`).
    private static func backdrop(_ theme: ThemeID, _ appearance: NSAppearance.Name) -> CGColor {
        var color = KiteTheme.nsColor(.terminalBackground, theme: theme).cgColor
        (NSAppearance(named: appearance) ?? NSAppearance.currentDrawing()).performAsCurrentDrawingAppearance {
            color = KiteTheme.nsColor(.terminalBackground, theme: theme).cgColor
        }
        return color
    }

    /// A project with the Swift sample file and two terminal sessions fed by `output`.
    private static func makeProject(_ output: SampleTerminalOutput, theme: ThemeID) async -> SnapshotProject {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let infos = [swiftFile: FileInfo(url: swiftFile, isDirectory: false, size: size, modificationDate: nil)]
        let status = GitStatusFactory.status(
            aheadBehind: GitAheadBehind(ahead: 2, behind: 1),
            root: SnapshotProject.root
        )
        let project = SnapshotProject(
            gitResult: .success(status),
            sessions: output.sessions(titles: tabTitles),
            extraInfos: infos
        )
        project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
        await project.fixture.lister.setChildren([FileNodeFactory.file("WordCounter.swift", in: app)], of: app)
        return project
    }

    private func render(
        _ theme: ThemeID,
        appearanceName: String,
        appearance: NSAppearance.Name,
        in directory: URL
    ) async throws {
        let output = SampleTerminalOutput()
        let project = await Self.makeProject(output, theme: theme)
        let workspace = try #require(await project.open())
        let palette = Palette(theme: theme)
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
            appearance: appearance
        )
        await SnapshotSessions.openTabs(Self.tabTitles.count, in: workspace.terminal)
        await project.expandPackages(in: workspace, nested: true)
        project.fixture.textFiles.setText(
            EditorSnapshotSample.swiftSource, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1)
        )
        await workspace.select(Self.swiftFile).value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        output.feedSample(ClaudeCodeSampleOutput.sessionText)
        try await SnapshotRenderer.render(
            window,
            name: "r6ws-\(theme.rawValue)",
            appearance: appearanceName,
            in: directory,
            backdrop: Self.backdrop(theme, appearance),
            terminalViews: output.realSessions.compactMap { $0.view as? NSView }
        )
        await project.close()
        window.close()
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func workspaceWithFileAndClaudeInEveryTheme() async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(ThemeID.allCases) {
            for (appearanceName, appearance) in matrix.appearances() {
                try await render(theme, appearanceName: appearanceName, appearance: appearance, in: directory)
            }
        }
    }
}
