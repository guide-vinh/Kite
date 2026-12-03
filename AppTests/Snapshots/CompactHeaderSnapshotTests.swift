import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `h21-*`): the workspace window's top rows above the code with
/// one Swift file open (`file`) and with no file open (`nofile`, the project summary), in Kite Sky light and dark and
/// in Dusk dark; `file` also in every theme in light and dark. `h21-measure.txt` records where the editor's text
/// starts below the window's top edge. Fakes only; the file's text is the fixed `EditorSnapshotSample`.
@MainActor
struct CompactHeaderSnapshotTests {
    private typealias Appearances = [(name: String, appearance: NSAppearance.Name)]

    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let swiftFile = app.appending(path: "WordCounter.swift", directoryHint: .notDirectory)
    private static let dark: Appearances = [("dark", .darkAqua)]

    private static func makeProject() -> SnapshotProject {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let infos = [swiftFile: FileInfo(url: swiftFile, isDirectory: false, size: size, modificationDate: nil)]
        let status = GitStatusFactory.status(root: SnapshotProject.root)
        return SnapshotProject(gitResult: .success(status), sessions: SnapshotSessions.threeTabs(), extraInfos: infos)
    }

    @Test(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
    func fileInKiteSkyAndDusk() async throws {
        try await render(
            "h21-file-kitesky",
            appearances: RenderMatrix(suite: Self.self).appearances(),
            theme: .kiteSky,
            opensFile: true
        )
        try await render(
            "h21-file-dusk", appearances: RenderMatrix(suite: Self.self).appearances(Self.dark), theme: .dusk,
            opensFile: true
        )
    }

    @Test(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
    func noFileInKiteSkyAndDusk() async throws {
        let matrix = RenderMatrix(suite: Self.self)
        try await render("h21-nofile-kitesky", appearances: matrix.appearances(), theme: .kiteSky)
        try await render("h21-nofile-dusk", appearances: matrix.appearances(Self.dark), theme: .dusk)
    }

    @Test(.tags(.rendering), .runsRendering, .enabled(if: SnapshotRenderer.isEnabled))
    func fileInEveryTheme() async throws {
        let matrix = RenderMatrix(suite: Self.self)
        for theme in matrix.themes(ThemeID.allCases) {
            let name = "h21-file-\(theme.rawValue.lowercased())"
            try await render(name, appearances: matrix.appearances(), theme: theme, opensFile: true)
        }
    }

    /// Writes the window-top-to-text distances of the `file` state (Kite Sky light) as `h21-measure.txt`.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func measureEditorTop() async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let (project, window) = try await openWindow(theme: .kiteSky, appearance: .aqua, opensFile: true)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        window.layoutIfNeeded()
        let textArea = try #require(EditorTopProbe.textAreaTop(in: window))
        let firstLine = try #require(EditorTopProbe.firstLineTop(in: window))
        let geometry = try #require(TitlebarGeometry(window: window))
        let report = """
        titlebar row height: \(geometry.rowHeight)
        window top to editor text area (scroll view) top: \(textArea)
        window top to first line fragment top: \(firstLine)

        """
        try Data(report.utf8).write(to: directory.appending(path: "h21-measure.txt"))
        await project.close()
        window.close()
    }

    private func render(
        _ name: String,
        appearances: Appearances,
        theme: ThemeID,
        opensFile: Bool = false
    ) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        for (appearanceName, appearance) in appearances {
            let (project, window) = try await openWindow(theme: theme, appearance: appearance, opensFile: opensFile)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    /// The workspace window in `theme`; with `opensFile`, the Swift file is open in the editor.
    private func openWindow(
        theme: ThemeID,
        appearance: NSAppearance.Name,
        opensFile: Bool
    ) async throws -> (SnapshotProject, NSWindow) {
        let palette = Palette(theme: theme)
        let project = Self.makeProject()
        project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
        await project.fixture.lister.setChildren(
            [FileNodeFactory.file("WordCounter.swift", in: Self.app)],
            of: Self.app
        )
        let workspace = try #require(await project.open())
        let window = SnapshotRenderer.window(
            with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
            appearance: appearance
        )
        await SnapshotSessions.openTabs(3, in: workspace.terminal)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        if opensFile {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1)
            )
            await workspace.select(Self.swiftFile).value
            #expect(workspace.editorTabs.activeEditor?.document?.language == .swift)
        } else {
            #expect(workspace.editorTabs.tabs.isEmpty)
        }
        return (project, window)
    }
}
