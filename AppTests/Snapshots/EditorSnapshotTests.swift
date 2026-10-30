import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Opt-in visual evidence (`KITE_SNAPSHOT_DIR`, files `ed-*`): the workspace window with a real Swift file open in
/// the editor (highlighting, line numbers, current line), a dirty document with the "changed on disk" banner, and
/// the binary-file notice over Get Info. Fakes only, except the file's text, which is this repository's own
/// `App/ViewModels/EditorSelectionFlow.swift`.
@MainActor
struct EditorSnapshotTests {
    private static let app = SnapshotProject.root.appending(path: "App", directoryHint: .isDirectory)
    private static let swiftFile = app.appending(path: "EditorSelectionFlow.swift", directoryHint: .notDirectory)
    private static let binaryFile = app.appending(path: "AppIcon.png", directoryHint: .notDirectory)
    private static let binarySize: Int64 = 48213
    /// The line the caret sits on (current-line band).
    private static let caretLine = 14

    /// This repository's real `EditorSelectionFlow.swift` (the test file's location gives the repository root).
    private static func realSwiftSource() throws -> String {
        let repository = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent()
        return try String(
            contentsOf: repository.appending(path: "App/ViewModels/EditorSelectionFlow.swift"), encoding: .utf8
        )
    }

    private static func makeProject() -> SnapshotProject {
        let infos = [
            swiftFile: FileInfo(url: swiftFile, isDirectory: false, size: 2214, modificationDate: nil),
            binaryFile: FileInfo(url: binaryFile, isDirectory: false, size: binarySize, modificationDate: nil),
        ]
        let status = GitStatusFactory.status(root: SnapshotProject.root)
        return SnapshotProject(gitResult: .success(status), sessions: SnapshotSessions.threeTabs(), extraInfos: infos)
    }

    /// Opens the project; `App/` holds the Swift file and the binary file.
    private static func openWorkspace(_ project: SnapshotProject) async -> WorkspaceViewModel? {
        await project.fixture.lister.setChildren([
            FileNodeFactory.file("AppIcon.png", in: app),
            FileNodeFactory.file("EditorSelectionFlow.swift", in: app),
        ], of: app)
        return await project.open()
    }

    /// Expands `App/` once the window's workspace has listed the root (expanding before the window's own start
    /// does not stick: the start lists the tree again).
    private static func expandApp(in workspace: WorkspaceViewModel) async throws {
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        _ = await Poll.until { workspace.tree.isRootLoaded }
        if let node = workspace.tree.rows.first(where: { $0.node.name == "App" })?.node {
            await workspace.tree.toggleExpansion(of: node)
        }
        #expect(workspace.tree.rows.contains { $0.node.url == swiftFile })
    }

    /// The editor's text view in `window` (the one whose scroll view has the line-number ruler).
    private static func editorTextView(in window: NSWindow) -> NSTextView? {
        var pending = window.contentView.map { [$0] } ?? []
        while !pending.isEmpty {
            let view = pending.removeFirst()
            if let textView = view as? NSTextView, textView.enclosingScrollView?.hasVerticalRuler == true {
                return textView
            }
            pending += view.subviews
        }
        return nil
    }

    /// Puts the caret at the start of `line` (1-based) and focuses the editor, so the current line shows.
    private static func placeCaret(onLine line: Int, in window: NSWindow) throws -> NSTextView {
        let textView = try #require(editorTextView(in: window))
        let text = textView.string as NSString
        var location = 0
        for _ in 1 ..< line {
            location = NSMaxRange(text.lineRange(for: NSRange(location: location, length: 0)))
        }
        window.makeFirstResponder(textView)
        textView.setSelectedRange(NSRange(location: location, length: 0))
        return textView
    }

    private func render(
        _ name: String,
        appearances: [(name: String, appearance: NSAppearance.Name)] = SnapshotRenderer.appearances,
        theme: ThemeID = AppSettings.appTheme.defaultValue,
        prepare: (SnapshotProject, WorkspaceViewModel, NSWindow) async throws -> Void
    ) async throws {
        guard let directory = try SnapshotRenderer.outputDirectory() else {
            return // Opt-in only.
        }
        let palette = Palette(theme: theme)
        for (appearanceName, appearance) in appearances {
            let project = Self.makeProject()
            project.fixture.store.set(theme, for: AppSettings.appTheme) // Read when the workspace is built.
            let workspace = try #require(await Self.openWorkspace(project))
            let window = SnapshotRenderer.window(
                with: ProjectWindowContent(viewModel: workspace).environment(\.palette, palette).tint(palette.accent),
                appearance: appearance
            )
            await SnapshotSessions.openTabs(3, in: workspace.terminal)
            try await Self.expandApp(in: workspace)
            try await prepare(project, workspace, window)
            try await SnapshotRenderer.render(window, name: name, appearance: appearanceName, in: directory)
            await project.close()
            window.close()
        }
    }

    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func swiftFileWithHighlighting() async throws {
        let source = try Self.realSwiftSource()
        try await render("ed-swift") { project, workspace, window in
            try await Self.openSwiftFile(source, project: project, workspace: workspace, window: window)
        }
    }

    /// The same file in a non-default app theme (Dusk, dark): the editor takes the app theme's colors.
    @Test(.enabled(if: SnapshotRenderer.isEnabled)) func swiftFileInDuskTheme() async throws {
        let source = try Self.realSwiftSource()
        let dark: [(name: String, appearance: NSAppearance.Name)] = [("dark", .darkAqua)]
        try await render("ed-swift-dusk", appearances: dark, theme: .dusk) { project, workspace, window in
            try await Self.openSwiftFile(source, project: project, workspace: workspace, window: window)
        }
    }

    /// Opens `source` as the Swift file and puts the caret on `caretLine`.
    private static func openSwiftFile(
        _ source: String,
        project: SnapshotProject,
        workspace: WorkspaceViewModel,
        window: NSWindow
    ) async throws {
        project.fixture.textFiles.setText(source, at: swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.select(swiftFile).value
        try await Task.sleep(for: SnapshotRenderer.settleTime)
        _ = try placeCaret(onLine: caretLine, in: window)
        #expect(workspace.editor.document?.language == .swift)
        #expect(workspace.selection == swiftFile) // The tree row is selected.
    }

    @Test func dirtyDocumentWithChangedOnDiskBanner() async throws {
        let source = try Self.realSwiftSource()
        try await render("ed-dirty-banner") { project, workspace, window in
            let files = project.fixture.textFiles
            files.setText(source, at: Self.swiftFile, fingerprint: FakeTextFileService.fingerprint(1))
            await workspace.select(Self.swiftFile).value
            try await Task.sleep(for: SnapshotRenderer.settleTime)
            let textView = try Self.placeCaret(onLine: Self.caretLine, in: window)
            textView.insertText("    // Edited in Kite\n", replacementRange: textView.selectedRange())
            files.setText(
                source + "\n// Edited by Claude Code\n",
                at: Self.swiftFile,
                fingerprint: FakeTextFileService.fingerprint(2)
            )
            let folder = FileChangeEvent(directories: [Self.app], gitMetadataChanged: false, requiresRescan: false)
            await workspace.handle(folder)
            #expect(workspace.editor.isDirty)
            #expect(workspace.editor.document?.pendingExternalChange != nil)
        }
    }

    @Test func binaryFileNotice() async throws {
        try await render("ed-binary", appearances: [("light", .aqua)]) { project, workspace, _ in
            project.fixture.textFiles.setLoad(.success(.binary(size: Self.binarySize)), for: Self.binaryFile)
            await workspace.select(Self.binaryFile).value
            #expect(workspace.editor.notice == .binary)
        }
    }
}
