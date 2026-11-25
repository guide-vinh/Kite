import CoreKit
import Foundation
@testable import Kite
import TerminalKit
import Testing

/// G11 (FR-TERM-100…102) in the workspace, with fake sessions over a temp folder of images: a ⌘-click's request opens
/// the viewer at once, then the tab's other printed images (in print order, existing files only) arrive for ←/→;
/// Quick Look of an existing file goes to the panel and of a missing one to the viewer's message; Open Last Image
/// shows the focused tab's newest image, the "no image" message without one, and nothing without a focused terminal.
/// Closing the viewer asks for the terminal's keyboard focus.
@MainActor
final class WorkspaceTerminalImageTests {
    private static let project = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    let folder: URL

    init() throws {
        folder = FileManager.default.temporaryDirectory
            .appending(path: "kite-g11-workspace-\(UUID().uuidString)", directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        for name in ["a.png", "b.png", "c.png"] {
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

    private func workspace(_ fixture: WorkspaceFixture) async throws -> (WorkspaceViewModel, FakeTerminalSession) {
        let workspace = fixture.makeWorkspace(project: Self.project)
        await workspace.environmentLoader.load()
        await workspace.terminal.activate()
        let session = try #require(workspace.terminal.tabs.first?.session as? FakeTerminalSession)
        let root = folder.path(percentEncoded: false)
        session.scrollbackTextResult = "Rendered \(root)/a.png\n\(root)/gone.png then \(root)/b.png\nagain \(root)/a.png"
        return (workspace, session)
    }

    private func request(
        _ url: URL, session: FakeTerminalSession, exists: Bool = true, action: TerminalImageRequest.Action = .view
    ) -> TerminalImageRequest {
        TerminalImageRequest(
            fileURL: url, fileExists: exists, projectRoot: Self.project, sessionID: session.id, action: action
        )
    }

    @Test func aClickOpensTheViewerThenTakesTheTabsImagesInPrintOrder() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await workspace(fixture)
        defer { workspace.close() }
        let task = workspace.showTerminalImage(request(file("b.png"), session: session))
        #expect(workspace.imageViewer.isOpen && workspace.imageViewer.files == [file("b.png")], "at once")
        await task?.value
        #expect(workspace.imageViewer.files == [file("b.png"), file("a.png")], "each once, at its last printing")
        #expect(workspace.imageViewer.currentURL == file("b.png"))
        #expect(session.scrollbackTextRequests.map(\.maxLines) == [Limits.terminalImageScanLines])
    }

    @Test func quickLookGoesToThePanelOrSaysTheFileIsMissing() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await workspace(fixture)
        defer { workspace.close() }
        #expect(workspace.showTerminalImage(request(file("a.png"), session: session, action: .quickLook)) == nil)
        #expect(fixture.quickLook.calls == [.init(files: [file("a.png")], index: 0)])
        #expect(!workspace.imageViewer.isOpen)
        let gone = file("gone.png")
        #expect(workspace.showTerminalImage(request(gone, session: session, exists: false, action: .quickLook)) == nil)
        await workspace.imageViewer.loadTask?.value
        #expect(workspace.imageViewer.message == .missing(name: "gone.png"))
        #expect(fixture.quickLook.calls.count == 1)
    }

    @Test func openLastImageNeedsAFocusedTerminalAndShowsItsNewestImage() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await workspace(fixture)
        defer { workspace.close() }
        #expect(workspace.openLastTerminalImage() == nil, "no focused terminal: nothing")
        workspace.terminal.updateFocus(tabID: workspace.terminal.tabs[0].id, isFocused: true)
        await workspace.openLastTerminalImage()?.value
        #expect(workspace.imageViewer.files == [file("b.png"), file("a.png")])
        #expect(workspace.imageViewer.currentURL == file("a.png"), "the newest")
        session.scrollbackTextResult = "no images here"
        await workspace.openLastTerminalImage()?.value
        #expect(workspace.imageViewer.message == .noImages && workspace.imageViewer.isOpen)
    }

    @Test func closingTheViewerAsksForTheTerminalsFocus() async throws {
        let fixture = WorkspaceFixture()
        let (workspace, session) = try await workspace(fixture)
        defer { workspace.close() }
        workspace.showTerminalImage(request(file("c.png"), session: session))
        let before = workspace.toolWindows.focusRequest(for: .terminal)
        workspace.imageViewer.close()
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == before + 1)
    }

    @Test func theDetectorKnowsTheViewersFormats() {
        for name in TerminalPrintedImages.imageExtensions {
            #expect(ImagePreviewFormat(url: URL(filePath: "/x/a.\(name)")) != nil, "\(name)")
        }
    }
}
