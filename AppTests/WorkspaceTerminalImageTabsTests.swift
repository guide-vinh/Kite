import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// IMGLINK (ADR 2026-12-05 terminal-image-links-in-tabs-mode): an image path clicked in a terminal in the editor area
/// (Tabs mode) opens the terminal's image viewer as the active editor tab of the terminal's pane, with the same ← / →
/// through the images that terminal printed and the same messages (missing file, no image) as the panel's viewer,
/// which stays closed. One viewer tab per window; closing the viewer closes its tab and the reverse. A terminal in the
/// panel still opens the panel's viewer, showing the panel first when it is closed or the editor area is maximized;
/// a Chat image follows the same rule (CROSSMODE F5).
@MainActor
final class WorkspaceTerminalImageTabsTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private static let readme = project.appending(path: "README.md")
    private static let names = ["a.png", "c.png", "b c ä.png"]
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-imglink-\(UUID().uuidString)", directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in Self.names {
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

    /// A workspace with one terminal tab (a fake session that printed a.png then c.png), its images decodable.
    private func launch(_ fixture: WorkspaceFixture) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        for name in Self.names {
            try fixture.images.setImage(width: 8, height: 4, fileSize: 1, for: file(name))
        }
        fixture.textFiles.setText("hello\n", at: Self.readme, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.tabs.first?.session as? FakeTerminalSession)
        let root = folder.path(percentEncoded: false)
        session.scrollbackTextResult = "\(root)/a.png\n\(root)/c.png\n"
        return (workspace, session)
    }

    /// The same workspace in Tabs mode.
    private func launchAsTabs(_ fixture: WorkspaceFixture) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        let (workspace, session) = try await launch(fixture)
        await workspace.showTerminalsAsTabs().value
        return (workspace, session)
    }

    private func request(_ url: URL, session: FakeTerminalSession, exists: Bool = true) -> TerminalImageRequest {
        TerminalImageRequest(
            fileURL: url, fileExists: exists, projectRoot: Self.project, sessionID: session.id, action: .view
        )
    }

    @Test func inTabsModeTheViewerOpensAsTheActiveTabAndStepsThroughThePrintedImages() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launchAsTabs(fixture)
        defer { workspace.close() }
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        let active = try #require(workspace.editorTabs.activeTab)
        #expect(active.imageViewer === workspace.tabImageViewer && active.fileName == "a.png")
        #expect(workspace.tabImageViewer.files == [file("a.png"), file("c.png")], "the terminal's printed images")
        #expect(!workspace.imageViewer.isOpen, "the panel's viewer would be hidden")
        #expect(workspace.editorTabs.tabs.contains { $0.terminal != nil }, "the terminal tab stays")
        workspace.tabImageViewer.showNext()
        #expect(active.fileName == "c.png" && active.displayURL == file("c.png"), "→ steps, the chip follows")
        workspace.tabImageViewer.showPrevious()
        #expect(workspace.tabImageViewer.currentURL == file("a.png"))
    }

    @Test func aSecondClickReusesTheViewerTab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launchAsTabs(fixture)
        defer { workspace.close() }
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        await workspace.editorTabs.selectFromStrip(try #require(workspace.editorTabs.tabs.first?.id))
        let unicode = file("b c ä.png")
        await workspace.showTerminalImage(request(unicode, session: session))?.value
        #expect(workspace.editorTabs.tabs.filter { $0.imageViewer != nil }.count == 1)
        #expect(workspace.editorTabs.activeTab?.imageViewer != nil && workspace.tabImageViewer.currentURL == unicode)
    }

    @Test func inSplitModeThePanelViewerStillOpens() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        #expect(workspace.imageViewer.isOpen && workspace.imageViewer.currentURL == file("a.png"))
        #expect(workspace.editorTabs.tabs.isEmpty && !workspace.tabImageViewer.isOpen)
    }

    @Test func aMissingImageSaysSoInTheViewerTab() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launchAsTabs(fixture)
        defer { workspace.close() }
        let gone = file("gone.png")
        fixture.images.setResult(.unreadable, for: gone)
        await workspace.showTerminalImage(request(gone, session: session, exists: false))?.value
        await workspace.tabImageViewer.loadTask?.value
        #expect(workspace.editorTabs.activeTab?.imageViewer != nil)
        #expect(workspace.tabImageViewer.message == .missing(name: "gone.png"))
    }

    @Test func withSplitPanesTheViewerOpensInTheTerminalsPane() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        await workspace.showTerminalsAsTabs().value
        let terminalTab = try #require(workspace.editorTabs.tab(forTerminal: workspace.terminal.tabs[0].id))
        await workspace.drop(.editorTab(terminalTab.id), atEdge: .secondary)?.value
        #expect(workspace.editorTabs.panes.focusedPane == .secondary)
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        #expect(workspace.editorTabs.activeTab(in: .secondary)?.imageViewer != nil)
        #expect(workspace.editorTabs.activeTab(in: .primary)?.url == Self.readme, "the other pane keeps its tab")
    }

    @Test func openLastImageInTabsModeShowsTheNewestOrTheNoImageMessage() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launchAsTabs(fixture)
        defer { workspace.close() }
        workspace.terminal.updateFocus(tabID: workspace.terminal.tabs[0].id, isFocused: true)
        await workspace.openLastTerminalImage()?.value
        #expect(workspace.editorTabs.activeTab?.imageViewer != nil)
        #expect(workspace.tabImageViewer.currentURL == file("c.png"), "the newest")
        session.scrollbackTextResult = "no images here"
        await workspace.openLastTerminalImage()?.value
        #expect(workspace.tabImageViewer.message == .noImages && workspace.tabImageViewer.isOpen)
        #expect(workspace.editorTabs.activeTab?.fileName == TerminalImageViewerText.title())
        #expect(!workspace.imageViewer.isOpen)
    }

    @Test func closingTheViewerClosesItsTabAndTheReverse() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launchAsTabs(fixture)
        defer { workspace.close() }
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        workspace.tabImageViewer.close()
        #expect(await Poll.until { workspace.editorTabs.imageViewerTab == nil })
        #expect(workspace.editorTabs.activeTab?.terminal != nil, "the terminal is shown again")
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        let tab = try #require(workspace.editorTabs.imageViewerTab)
        _ = await workspace.editorTabs.close(tab.id)
        #expect(!workspace.tabImageViewer.isOpen)
    }

    @Test func inSplitModeAClosedPanelOrAMaximizedEditorAreaIsShownForTheViewer() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await launch(fixture)
        defer { workspace.close() }
        workspace.toolWindows.hide(.terminal)
        #expect(!workspace.toolWindows.isVisible(.terminal))
        await workspace.showTerminalImage(request(file("a.png"), session: session))?.value
        #expect(workspace.toolWindows.isVisible(.terminal) && workspace.imageViewer.isOpen, "the panel is shown")
        workspace.imageViewer.close()
        await workspace.editorTabs.open(Self.readme, mode: .permanent)
        workspace.toolWindows.maximizeEditor()
        #expect(workspace.toolWindows.isEditorMaximized)
        await workspace.showTerminalImage(request(file("c.png"), session: session))?.value
        #expect(!workspace.toolWindows.isEditorMaximized && workspace.toolWindows.isVisible(.terminal))
        #expect(workspace.imageViewer.currentURL == file("c.png"))
    }

    @Test func aChatImageOpensInTheViewerTabInTabsModeAndShowsThePanelInSplitMode() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, _) = try await launch(fixture)
        defer { workspace.close() }
        let image = try DecodedImage(image: FakeImageFileLoader.image(width: 8, height: 4), fileSize: 1)
        workspace.toolWindows.hide(.terminal)
        #expect(workspace.showChatImage(image, name: "shot.png") == nil, "Split: the panel's viewer")
        #expect(workspace.toolWindows.isVisible(.terminal) && workspace.imageViewer.memoryImageName == "shot.png")
        workspace.imageViewer.close()
        await workspace.showTerminalsAsTabs().value
        await workspace.showChatImage(image, name: "shot.png")?.value
        let active = try #require(workspace.editorTabs.activeTab)
        #expect(active.imageViewer === workspace.tabImageViewer && active.fileName == "shot.png")
        #expect(!workspace.imageViewer.isOpen)
    }
}
