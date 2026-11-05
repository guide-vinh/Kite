import AppKit
import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

/// Go to Line and Recent Files through the workspace (`WorkspaceViewModel+EditorActions`), and when the Edit menu's
/// editor items are enabled (`EditorLineCommandRouter`).
@MainActor
struct EditorActionsWorkspaceTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let first = EditorFixture.file
    private let second = EditorFixture.other
    private let notes = EditorFixture.folder.appending(path: "notes.txt", directoryHint: .notDirectory)
    private static let lines = (1 ... 300).map { "let value\($0) = \($0)" }.joined(separator: "\n") + "\n"

    private func workspace() -> WorkspaceViewModel {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText(Self.lines, at: first, fingerprint: FakeTextFileService.fingerprint(1))
        fixture.textFiles.setText("two\nlines\n", at: second, fingerprint: FakeTextFileService.fingerprint(2))
        fixture.textFiles.setText("plain\n", at: notes, fingerprint: FakeTextFileService.fingerprint(3))
        return fixture.makeWorkspace(project: root)
    }

    // MARK: Go to Line

    @Test func goToLineMovesTheActiveEditorsCaret() async throws {
        let workspace = workspace()
        await workspace.select(first).value
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }

        workspace.showGoToLine()
        #expect(workspace.goToLine.isPresented)
        #expect(workspace.goToLine.lineCount == 301, "300 lines and the empty line after the last break")
        workspace.goToLine.query = "250:5"
        workspace.goToLine.confirm()

        let expected = document.buffer.range(line: 250, column: 5)
        #expect(hosted.textView.selectedRange() == NSRange(location: expected.location, length: 0))
        #expect(!workspace.goToLine.isPresented)
    }

    @Test func goToLinePastTheEndGoesToTheLastLine() async throws {
        let workspace = workspace()
        await workspace.select(second).value
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        defer { hosted.close() }
        workspace.showGoToLine()
        workspace.goToLine.query = "999"
        workspace.goToLine.confirm()
        #expect(hosted.textView.selectedRange() == NSRange(location: ("two\nlines\n" as NSString).length, length: 0))
    }

    @Test func goToLineNeedsAnOpenDocument() {
        let workspace = workspace()
        workspace.showGoToLine()
        #expect(!workspace.goToLine.isPresented)
    }

    // MARK: Recent Files

    @Test func recentFilesOpensThePreviousTab() async {
        let workspace = workspace()
        await workspace.openPermanently(first).value
        await workspace.openPermanently(second).value
        workspace.showRecentFiles()
        #expect(workspace.quickOpen.isPresented)
        #expect(workspace.quickOpen.rows.map(\.url) == [first, second])
        workspace.quickOpen.confirm()
        #expect(await Poll.until { workspace.editorTabs.activeEditor?.document?.buffer.isFocusRequested == true })
        #expect(workspace.editorTabs.activeTab?.url == first)
        #expect(workspace.selection == first, "the tree follows like a selection")
    }

    @Test func recentFilesAndGoToLineReplaceEachOther() async {
        let workspace = workspace()
        await workspace.select(first).value
        workspace.showGoToLine()
        workspace.showRecentFiles()
        #expect(!workspace.goToLine.isPresented)
        #expect(workspace.quickOpen.mode == .recentFiles)
        workspace.showGoToLine()
        #expect(!workspace.quickOpen.isPresented)
        #expect(workspace.goToLine.isPresented)
    }

    // MARK: Enabled state

    @Test func editorItemsNeedAFocusedEditorAndAWritableDocument() async throws {
        let workspace = workspace()
        await workspace.select(first).value
        var document = try #require(workspace.editorTabs.activeEditor?.document)
        #expect(EditorLineCommandRouter.canGoToLine(editorFocused: true, document: document))
        #expect(!EditorLineCommandRouter.canGoToLine(editorFocused: false, document: document))
        #expect(!EditorLineCommandRouter.canGoToLine(editorFocused: true, document: nil))
        for action in EditorLineAction.allCases {
            #expect(EditorLineCommandRouter.canPerform(action, editorFocused: true, document: document), "\(action)")
            #expect(!EditorLineCommandRouter.canPerform(action, editorFocused: false, document: document))
        }
        document.readOnlyReason = .notWritable
        #expect(EditorLineCommandRouter.canGoToLine(editorFocused: true, document: document), "read-only: Go to Line")
        #expect(!EditorLineCommandRouter.canEdit(editorFocused: true, document: document), "read-only: no Replace")
        for action in EditorLineAction.allCases {
            #expect(!EditorLineCommandRouter.canPerform(action, editorFocused: true, document: document))
        }
    }

    @Test func toggleCommentNeedsALineComment() async throws {
        let workspace = workspace()
        await workspace.select(notes).value
        let document = try #require(workspace.editorTabs.activeEditor?.document)
        #expect(document.language == .plainText)
        #expect(!EditorLineCommandRouter.canPerform(.toggleComment, editorFocused: true, document: document))
        #expect(EditorLineCommandRouter.canPerform(.duplicate, editorFocused: true, document: document))
    }
}
