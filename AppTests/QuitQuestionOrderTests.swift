import AppKit
import CoreKit
import Foundation
@testable import Kite
import Testing

/// Quitting while the windows stay usable: every window that has unsaved changes when its turn comes is asked
/// (also one edited while another question was open, or edited again after its answer), a closed window is
/// skipped, and each question's window is brought forward right before the question.
@MainActor
struct QuitQuestionOrderTests {
    /// One project window: its fixture, workspace and the hosted editor of its open (clean) file.
    private struct Window {
        let fixture: WorkspaceFixture
        let workspace: WorkspaceViewModel
        let hosted: HostedEditor
    }

    /// The open windows the guard reads; a test removes one to model a window closed meanwhile.
    private final class OpenWindows {
        var workspaces: [WorkspaceViewModel]

        init(_ windows: [Window]) {
            workspaces = windows.map(\.workspace)
        }
    }

    /// A window for `project` with one terminal tab and `EditorFixture.file` open and clean.
    private func window(_ project: String, busy: Bool = false, dirty: Bool = false) async throws -> Window {
        let fixture = WorkspaceFixture()
        let loader = ShellEnvironmentLoader(provider: fixture.provider)
        let workspace = fixture.makeWorkspace(
            project: URL(filePath: project, directoryHint: .isDirectory),
            loader: loader
        )
        await loader.load()
        await workspace.terminal.activate()
        if busy {
            fixture.sessionProvider.sessions[0].foregroundActivityResult = .running(processNames: ["claude"])
        }
        fixture.textFiles.setText("one\n", at: EditorFixture.file, fingerprint: FakeTextFileService.fingerprint(1))
        await workspace.select(EditorFixture.file).value
        let editor = try #require(workspace.editorTabs.activeEditor)
        let document = try #require(editor.document)
        let hosted = try #require(HostedEditor(document: document, editor: editor))
        if dirty {
            hosted.type("x")
        }
        return Window(fixture: fixture, workspace: workspace, hosted: hosted)
    }

    private func quit(
        _ windows: OpenWindows,
        forward: CallRecorder<String> = CallRecorder()
    ) -> CallRecorder<Bool> {
        let terminationGuard = TerminationGuard(workspaces: { windows.workspaces }) { workspace in
            let asking = workspace.terminal.terminationPrompter.prompt != nil || workspace.unsavedChanges.prompt != nil
            forward.record(asking ? "\(workspace.projectName) (late)" : workspace.projectName)
        }
        let replies = CallRecorder<Bool>()
        #expect(terminationGuard.shouldTerminate { replies.record($0) } == .terminateLater)
        return replies
    }

    private func savePrompt(of window: Window) async -> Bool {
        await Poll.until { window.workspace.unsavedChanges.prompt?.reason == .quit }
    }

    // MARK: B1 — a window that gets dirty later is asked

    @Test func windowEditedDuringTheTerminalQuestionIsAskedBeforeQuitting() async throws {
        let alpha = try await window("/alpha", busy: true)
        let beta = try await window("/beta")
        defer { alpha.hosted.close(); beta.hosted.close() }
        let replies = quit(OpenWindows([alpha, beta]))
        #expect(await Poll.until { alpha.workspace.terminal.terminationPrompter.prompt != nil })
        beta.hosted.type("x")
        alpha.workspace.terminal.terminationPrompter.answer(true)
        #expect(await savePrompt(of: beta))
        #expect(replies.count == 0, "no reply while a dirty window was not asked")
        beta.workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
    }

    @Test func windowEditedDuringAnotherWindowsSaveQuestionIsAsked() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta")
        defer { alpha.hosted.close(); beta.hosted.close() }
        let replies = quit(OpenWindows([alpha, beta]))
        #expect(await savePrompt(of: alpha))
        beta.hosted.type("y")
        alpha.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: beta))
        #expect(replies.count == 0)
        beta.workspace.unsavedChanges.answer(.save)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
        #expect(beta.fixture.textFiles.saves.map(\.text) == ["yone\n"])
        #expect(
            alpha.workspace.unsavedChanges.prompt == nil,
            "answered Don't Save and not edited since: not asked again"
        )
    }

    @Test func cancelOnTheLateWindowCancelsTheQuit() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta")
        defer { alpha.hosted.close(); beta.hosted.close() }
        let replies = quit(OpenWindows([alpha, beta]))
        #expect(await savePrompt(of: alpha))
        beta.hosted.type("y")
        alpha.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: beta))
        beta.workspace.unsavedChanges.answer(.cancel)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [false])
    }

    @Test func windowClosedDuringAQuestionIsSkipped() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta", dirty: true)
        defer { alpha.hosted.close(); beta.hosted.close() }
        let windows = OpenWindows([alpha, beta])
        let replies = quit(windows)
        #expect(await savePrompt(of: alpha))
        windows.workspaces.removeAll { $0 === beta.workspace }
        alpha.workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
        #expect(beta.workspace.unsavedChanges.prompt == nil)
    }

    @Test func answeredWindowEditedAgainIsAskedAgain() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta", dirty: true)
        defer { alpha.hosted.close(); beta.hosted.close() }
        let replies = quit(OpenWindows([alpha, beta]))
        #expect(await savePrompt(of: alpha))
        alpha.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: beta))
        alpha.hosted.type("z") // Edited again while beta's question is open.
        beta.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: alpha))
        #expect(replies.count == 0)
        alpha.workspace.unsavedChanges.answer(.save)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [true])
        #expect(alpha.fixture.textFiles.saves.map(\.text) == ["xzone\n"])
    }

    @Test func savedWindowEditedAgainIsAskedAgain() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta", dirty: true)
        defer { alpha.hosted.close(); beta.hosted.close() }
        let replies = quit(OpenWindows([alpha, beta]))
        #expect(await savePrompt(of: alpha))
        alpha.workspace.unsavedChanges.answer(.save)
        #expect(await savePrompt(of: beta))
        #expect(!alpha.workspace.editorTabs.isDirty)
        alpha.hosted.type("z")
        beta.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: alpha))
        alpha.workspace.unsavedChanges.answer(.cancel)
        #expect(await Poll.until { replies.count == 1 })
        #expect(replies.values == [false])
    }

    // MARK: B2 — the asking window comes forward first

    @Test func eachQuestionsWindowIsBroughtForwardBeforeItsQuestion() async throws {
        let alpha = try await window("/alpha", busy: true)
        let beta = try await window("/beta", dirty: true)
        let gamma = try await window("/gamma", dirty: true)
        defer { alpha.hosted.close(); beta.hosted.close(); gamma.hosted.close() }
        let forward = CallRecorder<String>()
        let replies = quit(OpenWindows([alpha, beta, gamma]), forward: forward)
        #expect(await Poll.until { alpha.workspace.terminal.terminationPrompter.prompt != nil })
        #expect(forward.values == ["alpha"])
        alpha.workspace.terminal.terminationPrompter.answer(true)
        #expect(await savePrompt(of: beta))
        #expect(forward.values == ["alpha", "beta"])
        beta.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: gamma))
        #expect(forward.values == ["alpha", "beta", "gamma"], "each window forward before (not after) its question")
        gamma.workspace.unsavedChanges.answer(.dontSave)
        #expect(await Poll.until { replies.count == 1 })
        #expect(forward.count == 3)
    }

    @Test func theDefaultBringForwardUsesTheWorkspacesWindowActivator() async throws {
        let alpha = try await window("/alpha", dirty: true)
        let beta = try await window("/beta", dirty: true)
        defer { alpha.hosted.close(); beta.hosted.close() }
        let activations = CallRecorder<String>()
        alpha.workspace.windowActivator = { activations.record("alpha") }
        beta.workspace.windowActivator = { activations.record("beta") }
        let terminationGuard = TerminationGuard { [alpha.workspace, beta.workspace] }
        _ = terminationGuard.shouldTerminate { _ in }
        #expect(await savePrompt(of: alpha))
        #expect(activations.values == ["alpha"])
        alpha.workspace.unsavedChanges.answer(.dontSave)
        #expect(await savePrompt(of: beta))
        #expect(activations.values == ["alpha", "beta"])
        beta.workspace.unsavedChanges.answer(.cancel)
    }

    @Test func orderFrontShowsAWindowThatWasOrderedOut() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 200, height: 100), styleMask: [.titled, .closable],
            backing: .buffered, defer: false
        )
        window.isReleasedWhenClosed = false
        defer { window.close() }
        #expect(!window.isVisible)
        ProjectWindowObserverView.orderFront(window)
        #expect(window.isVisible)
    }
}
