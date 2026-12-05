import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// IMGLINK (ADR 2026-12-05 terminal-image-links-in-tabs-mode): a ⌘-clicked image path from a terminal in the editor
/// area (Tabs mode) opens as the active editor tab of the terminal's pane, the image preview; the panel's viewer, which
/// the hidden panel would not show, stays closed. A terminal in the panel still opens the viewer. A missing file opens
/// a tab with the "not found" notice; Open Last Image opens the newest image as a tab.
@MainActor
final class WorkspaceTerminalImageTabsTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-imglink-\(UUID().uuidString)", directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["a.png", "b c ä.png"] {
            try Data([1]).write(to: folder.appending(path: name))
        }
    }

    deinit {
        // Best effort: a leftover temp folder is harmless and the next run uses a new name.
        try? FileManager.default.removeItem(at: folder)
    }

    private func file(_ name: String) -> URL {
        folder.appending(path: name)
    }

    /// A workspace with one terminal tab (a fake session) and the fixture's images decodable.
    private func launch(_ fixture: WorkspaceFixture) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        for name in ["a.png", "b c ä.png"] {
            try fixture.images.setImage(width: 8, height: 4, fileSize: 1, for: file(name))
        }
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.tabs.first?.session as? FakeTerminalSession)
        session.scrollbackTextResult = "\(file("a.png").path(percentEncoded: false))\n"
        return (workspace, session)
    }

    private func request(_ url: URL, session: FakeTerminalSession, exists: Bool = true) -> TerminalImageRequest {
        TerminalImageRequest(
            fileURL: url, fileExists: exists, projectRoot: Self.project, sessionID: session.id, action: .view
        )
    }

    @Test func inTabsModeTheImageOpensAsTheActiveEditorTab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        let image = file("b c ä.png")
        await workspace.showTerminalImage(request(image, session: session))?.value
        let active = try #require(workspace.editorTabs.activeTab)
        #expect(active.url == image && active.editor.image != nil, "the image preview is the active tab")
        #expect(!workspace.imageViewer.isOpen, "the panel's viewer would be hidden")
        #expect(workspace.editorTabs.tabs.contains { $0.terminal?.id == workspace.terminal.tabs[0].id })
    }

    @Test func inSplitModeTheViewerStillOpens() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        #expect(workspace.imageViewer.isOpen && workspace.imageViewer.currentURL == file("a.png"))
        #expect(workspace.editorTabs.tabs.isEmpty)
    }

    @Test func aMissingImageOpensATabWithTheNotFoundNotice() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        let gone = file("gone.png")
        fixture.images.setResult(.unreadable, for: gone) // As the real loader reads a missing file.
        fixture.textFiles.setLoad(.failure(.notFound(path: gone.path(percentEncoded: false))), for: gone)
        await workspace.showTerminalImage(request(gone, session: session, exists: false))?.value
        #expect(workspace.editorTabs.activeTab?.url == gone)
        #expect(workspace.editorTabs.activeTab?.editor.notice == .notFound)
        #expect(!workspace.imageViewer.isOpen)
    }

    @Test func withSplitPanesTheImageOpensInTheTerminalsPane() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        await workspace.showTerminalsAsTabs().value
        let terminalTab = try #require(workspace.editorTabs.tab(forTerminal: workspace.terminal.tabs[0].id))
        await workspace.drop(.editorTab(terminalTab.id), atEdge: .secondary)?.value
        #expect(workspace.editorTabs.panes.focusedPane == .secondary)
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        let shown = workspace.editorTabs.activeTab(in: .secondary)
        #expect(shown?.url == file("a.png") && shown?.editor.image != nil)
        #expect(workspace.editorTabs.activeTab(in: .primary)?.url == Self.readme, "the other pane keeps its tab")
    }

    @Test func openLastImageFromAnEditorAreaTerminalOpensATab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalsAsTabs().value
        workspace.terminal.updateFocus(tabID: workspace.terminal.tabs[0].id, isFocused: true)
        await workspace.openLastTerminalImage()?.value
        #expect(workspace.editorTabs.activeTab?.url == file("a.png"))
        #expect(!workspace.imageViewer.isOpen)
    }
}
