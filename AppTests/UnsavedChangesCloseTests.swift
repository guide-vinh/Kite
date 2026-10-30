import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Closing a project window and quitting the app while editor tabs have unsaved changes.
@MainActor
struct UnsavedChangesCloseTests {
    private let root = URL(filePath: "/project", directoryHint: .isDirectory)
    private let file = EditorFixture.file

    private func workspace(dirty: Bool) async throws -> (WorkspaceFixture, WorkspaceViewModel, HostedEditor?) {
        let fixture = WorkspaceFixture()
        fixture.textFiles.setText("one\n", at: file, fingerprint: FakeTextFileService.fingerprint(1))
        let workspace = fixture.makeWorkspace(project: root)
        await workspace.select(file).value
        guard dirty else {
            return (fixture, workspace, nil)
        }
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        hosted.type("x")
        return (fixture, workspace, hosted)
    }

    @Test func cleanWindowClosesAtOnce() async throws {
        let (_, workspace, _) = try await workspace(dirty: false)
        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) })
        #expect(workspace.unsavedChanges.prompt == nil)
        #expect(closes.count == 0, "a window allowed to close is closed by AppKit, not by the callback")
    }

    @Test func dirtyWindowStaysOpenAndAsks() async throws {
        let (_, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) } == false)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .closeWindow })

        workspace.unsavedChanges.answer(.cancel)
        try await Task.sleep(for: Poll.interval * 4)
        #expect(closes.count == 0, "Cancel keeps the window open")
    }

    @Test func dontSaveClosesTheWindow() async throws {
        let (fixture, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let closes = CallRecorder<Void>()
        _ = workspace.shouldCloseWindow { closes.record(()) }
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { closes.count == 1 })
        #expect(fixture.textFiles.saves.isEmpty)
    }

    @Test func saveWritesThenClosesTheWindow() async throws {
        let (fixture, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let closes = CallRecorder<Void>()
        _ = workspace.shouldCloseWindow { closes.record(()) }
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.save)
        #expect(await Poll.until { closes.count == 1 })
        #expect(fixture.textFiles.saves.map(\.text) == ["xone\n"])
        #expect(!workspace.editorTabs.isDirty)
    }

    @Test func quitWithoutUnsavedChangesTerminatesNow() async throws {
        let (_, workspace, _) = try await workspace(dirty: false)
        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateNow)
        #expect(replies.count == 0)
    }

    @Test func cancelInTheQuitQuestionRepliesCancel() async throws {
        let (_, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateLater)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .quit })
        workspace.unsavedChanges.answer(.cancel)
        #expect(await Poll.until { replies.count > 0 })
        #expect(replies.values == [false], "reply(toApplicationShouldTerminate: false) = .terminateCancel")
    }

    @Test func dontSaveInTheQuitQuestionRepliesQuit() async throws {
        let (_, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        _ = terminationGuard.shouldTerminate { replies.record($0) }
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { replies.count > 0 })
        #expect(replies.values == [true])
    }

    @Test func appDelegateWithoutAGuardTerminatesNow() {
        let delegate = KiteAppDelegate()
        #expect(delegate.applicationShouldTerminate(NSApplication.shared) == .terminateNow)
    }

    @Test func documentEditedFollowsDirtyAndUndo() async throws {
        let (_, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        let observer = ProjectWindowObserverView()
        window.contentView?.addSubview(observer)
        observer.isDocumentEdited = workspace.editorTabs.isDirty
        #expect(window.isDocumentEdited)
        workspace.editorTabs.activeEditor?.document?.buffer.undoManager.undo()
        observer.isDocumentEdited = workspace.editorTabs.isDirty
        #expect(!window.isDocumentEdited, "undo back to the saved text is clean")
        observer.removeFromSuperview()
    }

    /// Two dirty tabs: ONE question for the window listing both; Save All saves both, then the window closes.
    @Test func windowWithTwoDirtyTabsAsksOnceAndSaveAllClosesIt() async throws {
        let (fixture, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let other = EditorFixture.other
        fixture.textFiles.setText("two\n", at: other, fingerprint: FakeTextFileService.fingerprint(2))
        await workspace.editorTabs.open(other, mode: .permanent)
        let editor = try #require(workspace.editorTabs.activeEditor)
        let otherDocument = try #require(editor.document)
        let otherHosted = try #require(HostedEditor(document: otherDocument, editor: editor))
        defer { otherHosted.close() }
        otherHosted.type("y")

        let closes = CallRecorder<Void>()
        #expect(workspace.shouldCloseWindow { closes.record(()) } == false)
        #expect(await Poll.until { workspace.unsavedChanges.prompt != nil })
        #expect(workspace.unsavedChanges.prompt?.fileNames == ["main.swift", "other.swift"])
        #expect(workspace.unsavedChanges.prompt?.reason == .closeWindow)
        workspace.unsavedChanges.answer(.save)
        #expect(await Poll.until { closes.count == 1 })
        #expect(fixture.textFiles.saves.map(\.text) == ["xone\n", "ytwo\n"])
    }

    /// Quitting with two dirty tabs in one window asks once for that window.
    @Test func quitWithTwoDirtyTabsAsksOnce() async throws {
        let (fixture, workspace, hosted) = try await workspace(dirty: true)
        defer { hosted?.close() }
        let other = EditorFixture.other
        fixture.textFiles.setText("two\n", at: other, fingerprint: FakeTextFileService.fingerprint(2))
        await workspace.editorTabs.open(other, mode: .permanent)
        let editor = try #require(workspace.editorTabs.activeEditor)
        let otherDocument = try #require(editor.document)
        let otherHosted = try #require(HostedEditor(document: otherDocument, editor: editor))
        defer { otherHosted.close() }
        otherHosted.type("y")

        let terminationGuard = TerminationGuard { [workspace] }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateLater)
        #expect(await Poll.until { workspace.unsavedChanges.prompt?.reason == .quit })
        #expect(workspace.unsavedChanges.prompt?.fileNames == ["main.swift", "other.swift"])
        workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { replies.count > 0 })
        #expect(replies.values == [true])
        #expect(fixture.textFiles.saves.isEmpty)
    }
}
