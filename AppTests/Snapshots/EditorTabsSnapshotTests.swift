import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `et-*`): the workspace window with four editor tabs — a plain
/// one, a dirty one (dot), the active one (accent line, editor below) and the preview tab (italic) — in Kite Sky
/// light and dark and in Dusk dark. Fakes only; every file's text is the fixed `EditorSnapshotSample`.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorTabsSnapshotTests {
    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let plain = file("AppEnvironment.swift")
    private static let dirty = file("WorkspaceViewModel.swift")
    private static let active = file("WordCounter.swift")
    private static let preview = file("README.md")
    private static let files = [plain, dirty, active, preview]

    private static func file(_ name: String) -> URL {
        app.appending(path: name, directoryHint: .notDirectory)
    }

    private static func makeProject() -> SnapshotProject {
        let size = Int64(EditorSnapshotSample.swiftSource.utf8.count)
        let infos = Dictionary(uniqueKeysWithValues: files.map {
            ($0, FileInfo(url: $0, isDirectory: false, size: size, modificationDate: nil))
        })
        let status = GitStatusFactory.status(root: SnapshotProject.root)
        return SnapshotProject(gitResult: .success(status), sessions: SnapshotSessions.threeTabs(), extraInfos: infos)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func fourTabsInKiteSky() async throws {
        try await render("et-kitesky", appearances: RenderMatrix(suite: Self.self).appearances(), theme: .kiteSky)
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func fourTabsInDusk() async throws {
        try await render(
            "et-dusk",
            appearances: RenderMatrix(suite: Self.self).appearances([("dark", .darkAqua)]),
            theme: .dusk
        )
    }

    private func render(
        _ name: String,
        appearances: [(name: String, appearance: NSAppearance.Name)],
        theme: ThemeID
    ) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in appearances {
            let project = Self.makeProject()
            project.fixture.store.set(theme, for: AppSettings.appTheme)
            project.fixture.store.set(true, for: AppSettings.editorUsesPreviewTab) // The fourth tab is the preview.
            await project.fixture.lister.setChildren(Self.files.map {
                FileNodeFactory.file($0.lastPathComponent, in: Self.app)
            }, of: Self.app)
            let workspace = try #require(await project.open())
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            try await openFourTabs(project: project, workspace: workspace)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    /// Plain, dirty (typed into through a hosted editor), active (caret on `caretLine`), then the preview tab, which
    /// opens after the active one; the active tab is shown again at the end.
    private func openFourTabs(project: SnapshotProject, workspace: WorkspaceViewModel) async throws {
        for url in Self.files {
            project.fixture.textFiles.setText(
                EditorSnapshotSample.swiftSource, at: url, fingerprint: FakeTextFileService.fingerprint(1)
            )
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        let tabs = workspace.editorTabs
        await tabs.open(Self.plain, mode: .permanent)
        await tabs.open(Self.dirty, mode: .permanent)
        let dirtyTab = try #require(tabs.activeTab)
        let document = try #require(dirtyTab.editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: dirtyTab.editor))
        hosted.type("// Edited\n")
        hosted.close()
        await tabs.open(Self.active, mode: .permanent)
        await workspace.select(Self.preview).value
        try await tabs.activate(#require(tabs.tab(for: Self.active)).id)
        let caret = try #require(tabs.activeEditor?.document?.buffer)
        caret.requestSelection(caret.range(line: EditorSnapshotSample.caretLine, column: 1))
        #expect(tabs.tabs.map(\.url) == Self.files)
        #expect(tabs.tabs.map(\.isPreview) == [false, false, false, true])
        #expect(tabs.tabs.map(\.isDirty) == [false, true, false, false])
        #expect(tabs.activeTab?.url == Self.active)
    }
}
