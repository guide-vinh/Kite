import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `e44b-*`) for step 44 items 7 and 8: a Markdown note with its
/// preview side by side (wide window) and the preview alone (minimum window), and an image tab fitted and zoomed in,
/// each light and dark, Medium and Extra Large, English and Vietnamese, the terminal panel hidden. Fakes only; the note
/// is the fixed
/// `EditorPreviewSnapshotSample`, the image a generated one.
@MainActor
@Suite(.tags(.rendering), .runsRendering)
struct EditorPreviewSnapshotTests {
    enum Shot: String, CaseIterable, Sendable {
        case markdownWide = "markdown-wide"
        case markdownMinimum = "markdown-min"
        case imageFit = "image-fit"
        case imageZoomed = "image-zoom"
    }

    nonisolated static let sizes: [UITextSize] = [.medium, .extraLarge]
    static let languages = ["en", "vi"]

    private static let docs = SnapshotProject.root.appending(path: "docs", directoryHint: .isDirectory)
    private static let note = docs.appending(path: "README.md", directoryHint: .notDirectory)
    private static let image = docs.appending(path: "kite-icon.png", directoryHint: .notDirectory)
    private static let localImage = SnapshotProject.root.appending(
        path: EditorPreviewSnapshotSample.localImagePath, directoryHint: .notDirectory
    )

    @Test(
        .enabled(if: SnapshotRenderer.isEnabled), arguments: Shot.allCases,
        RenderMatrix(suite: EditorPreviewSnapshotTests.self).sizes(EditorPreviewSnapshotTests.sizes)
    )
    func preview(_ shot: Shot, size: UITextSize) async throws {
        let directory = try #require(try SnapshotRenderer.outputDirectory())
        let matrix = RenderMatrix(suite: Self.self).with(size: size, in: Self.sizes)
        for language in matrix.languages(Self.languages) {
            for (appearanceName, appearance) in matrix.with(language: language, in: Self.languages).appearances() {
                let name = "e44b-\(shot.rawValue)-\(size.rawValue)-\(language)"
                try await render(shot, size: size, language: language, appearance: appearance) { window in
                    try await SnapshotRenderer.render(
                        window, name: name, appearance: appearanceName, in: directory
                    )
                }
            }
        }
    }

    private func render(
        _ shot: Shot,
        size: UITextSize,
        language: String,
        appearance: NSAppearance.Name,
        capture: (NSWindow) async throws -> Void
    ) async throws {
        let project = SnapshotProject(
            gitResult: .success(GitStatusFactory.status(root: SnapshotProject.root)),
            sessions: SnapshotSessions.threeTabs(),
            extraInfos: Self.infos
        )
        project.fixture.store.set(ThemeID.kiteSky, for: AppSettings.appTheme)
        project.fixture.store.set(false, for: AppSettings.terminalVisible) // The previews get the full height.
        let workspace = try #require(await project.open())
        let content = ProjectWindowContent(viewModel: workspace)
            .appTheme(TextSizeSnapshotTests.theme(size))
            .environment(\.locale, Locale(identifier: language))
        let window = SnapshotRenderer.window(with: content, appearance: appearance, size: Self.windowSize(shot, size))
        switch shot {
        case .markdownWide, .markdownMinimum:
            try await Self.openNote(project: project, workspace: workspace)
        case .imageFit, .imageZoomed:
            try await Self.openImage(project: project, workspace: workspace, zoomed: shot == .imageZoomed)
        }
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        try await capture(window)
        await project.close()
        window.close()
    }

    /// Get Info of the two files (the tab strip's Info button).
    private static let infos = [
        note: FileInfo(
            url: note, isDirectory: false, size: Int64(EditorPreviewSnapshotSample.note.utf8.count),
            modificationDate: nil
        ),
        image: FileInfo(url: image, isDirectory: false, size: 48213, modificationDate: nil),
    ]

    private static func windowSize(_ shot: Shot, _ size: UITextSize) -> NSSize {
        guard shot == .markdownMinimum else {
            return SnapshotRenderer.windowSize
        }
        let scale = size.scale
        return NSSize(width: scale.length(Layout.windowMinWidth), height: scale.length(Layout.windowMinHeight))
    }

    /// Opens the note with its preview on; the local image decodes from the fake loader, the remote one never loads.
    private static func openNote(project: SnapshotProject, workspace: WorkspaceViewModel) async throws {
        try project.fixture.images.setImage(width: 240, height: 100, fileSize: 36500, for: localImage)
        project.fixture.textFiles.setText(
            EditorPreviewSnapshotSample.note, at: note, fingerprint: FakeTextFileService.fingerprint(1)
        )
        await workspace.editorTabs.open(note, mode: .permanent)
        workspace.editorTabs.toggleMarkdownPreviewOfActiveTab()
        let preview = try #require(workspace.editorTabs.activeTab?.markdownPreview)
        #expect(await waitUntil {
            if case .blocks = preview.content {
                return true
            }
            return false
        })
    }

    /// Opens a generated 640 × 400 image; `zoomed` shows it at 200 % (Actual Size, then Zoom In twice).
    private static func openImage(project: SnapshotProject, workspace: WorkspaceViewModel, zoomed: Bool) async throws {
        try project.fixture.images.setImage(width: 640, height: 400, fileSize: 48213, for: image)
        await workspace.editorTabs.open(image, mode: .permanent)
        let preview = try #require(workspace.editorTabs.activeEditor?.image)
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        if zoomed {
            preview.actualSize()
            preview.zoomIn(in: .zero) // From a fixed scale the area plays no part.
            preview.zoomIn(in: .zero)
            #expect(preview.zoom.mode == .scale(2))
        }
    }
}
