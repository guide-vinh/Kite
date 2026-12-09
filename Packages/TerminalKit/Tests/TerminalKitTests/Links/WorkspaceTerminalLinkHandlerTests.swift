import Foundation
@testable import TerminalKit
import Testing

/// The production link handler against a fake workspace (brief T12 B test 2): web URLs go to `open`, files are
/// revealed, project files go to the App's editor closure, or are revealed while it is nil; a file URL can never
/// reach `open`. Nothing real is opened.
@MainActor
struct WorkspaceTerminalLinkHandlerTests {
    private static let file = URL(filePath: "/project/src/a.swift")

    @Test func webURLOpensThroughTheWorkspace() throws {
        let workspace = FakeWorkspace()
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger)
        let url = try #require(URL(string: "https://example.com/a"))
        handler.openWeb(url)
        #expect(workspace.opened == [url])
        #expect(workspace.revealed.isEmpty)
    }

    @Test func fileURLNeverReachesOpen() {
        let workspace = FakeWorkspace()
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger)
        handler.openWeb(Self.file)
        #expect(workspace.opened.isEmpty)
    }

    @Test func revealSelectsTheFileInFinder() {
        let workspace = FakeWorkspace()
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger)
        handler.revealInFinder(Self.file)
        #expect(workspace.revealed == [[Self.file]])
        #expect(workspace.opened.isEmpty)
    }

    /// FOLDERLINK: a folder goes to Finder's file viewer, never to `open`; when that fails it is selected instead.
    @Test func folderIsShownInFinderAndNeverOpened() {
        let workspace = FakeWorkspace()
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger)
        let folder = URL(filePath: "/project/my out", directoryHint: .notDirectory)
        handler.openFolder(folder)
        #expect(workspace.shownFolders == ["/project/my out"])
        #expect(workspace.revealed.isEmpty)
        workspace.showsFolders = false
        handler.openFolder(folder)
        #expect(workspace.revealed == [[folder]])
        #expect(workspace.opened.isEmpty)
    }

    @Test func openInEditorWithoutTheAppClosureReveals() {
        let workspace = FakeWorkspace()
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger)
        handler.openInEditor(Self.file, line: TerminalFileLine(line: 3))
        #expect(workspace.revealed == [[Self.file]])
        #expect(workspace.opened.isEmpty)
    }

    @Test func openInEditorUsesTheAppClosure() {
        let workspace = FakeWorkspace()
        var edited: [URL] = []
        var lines: [TerminalFileLine?] = []
        let handler = WorkspaceTerminalLinkHandler(workspace: workspace, logger: TerminalTestSupport.logger) {
            edited.append($0)
            lines.append($1)
        }
        handler.openInEditor(Self.file, line: TerminalFileLine(line: 7, column: 2))
        handler.openInEditor(Self.file, line: nil)
        #expect(edited == [Self.file, Self.file])
        #expect(lines == [TerminalFileLine(line: 7, column: 2), nil])
        #expect(workspace.revealed.isEmpty)
        #expect(workspace.opened.isEmpty)
    }

    @Test func routingLabelsNeverHoldTheLink() {
        let actions: [TerminalLinkAction] = [
            .openWeb(Self.file), .openInEditor(Self.file, nil), .revealInFinder(Self.file), .ignore(.scheme),
        ]
        for action in actions {
            #expect(!action.logLabel.contains("/"))
        }
    }
}
