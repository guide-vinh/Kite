import AppKit
import EditorKit
@testable import Kite
import Testing

/// Keyboard focus around View > Markdown Preview (FR-EDIT-35): turning the preview on beside the editor keeps the
/// same editor (and its focus); turning it off gives the editor focus, also after a preview shown alone in a narrow
/// window (a new editor, focused once on screen).
@MainActor
struct MarkdownPreviewFocusTests {
    private static let notes = SnapshotProject.root.appending(path: "Notes.md", directoryHint: .notDirectory)
    private static let fixtureNotes = EditorTabsFixture.file("notes.md")

    // MARK: View model

    private func fixtureWithNotes() async -> EditorTabsFixture {
        let fixture = EditorTabsFixture()
        fixture.service.setText("# Notes\n", at: Self.fixtureNotes, fingerprint: FakeTextFileService.fingerprint(7))
        await fixture.tabs.open(Self.fixtureNotes, mode: .permanent)
        return fixture
    }

    @Test func turningThePreviewOffAsksForEditorFocus() async throws {
        let fixture = await fixtureWithNotes()
        let buffer = try #require(fixture.tabs.activeEditor?.document?.buffer)
        #expect(!buffer.isFocusRequested, "opening asks for nothing")
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(fixture.tabs.isMarkdownPreviewShown)
        #expect(!buffer.isFocusRequested, "on: the editor beside the preview keeps whatever focus it had")
        fixture.tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(!fixture.tabs.isMarkdownPreviewShown)
        #expect(buffer.isFocusRequested, "off: the editor takes focus (no editor on screen here: still pending)")
    }

    // MARK: Hosted

    private func make(size: NSSize = SnapshotRenderer.windowSize) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, windowSize: size, files: [Self.notes]
        )
        #expect(await Poll.until { harness.editorFrame() != nil })
        return harness
    }

    private func editorTextView(_ harness: ToolWindowsWindow) -> NSTextView? {
        harness.window.layoutIfNeeded()
        return harness.window.contentView.flatMap(HostedEditor.firstTextView(in:))
    }

    private func firstResponderIsEditor(_ harness: ToolWindowsWindow) -> Bool {
        guard let textView = editorTextView(harness) else {
            return false
        }
        return harness.window.firstResponder === textView
    }

    @Test func theFocusedEditorKeepsTheKeyboardWhenThePreviewOpensBesideIt() async throws {
        let harness = try await make()
        let tabs = harness.workspace.editorTabs
        let editor = try #require(editorTextView(harness))
        let fullWidth = try #require(harness.editorFrame()).width
        #expect(harness.window.makeFirstResponder(editor))
        #expect(await Poll.until { tabs.isEditorFocused })
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(await Poll.until { (harness.editorFrame()?.width ?? fullWidth) < fullWidth }, "beside the preview")
        #expect(editorTextView(harness) === editor, "the same editor, not a new one")
        #expect(harness.window.firstResponder === editor)
        #expect(tabs.isEditorFocused)
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(await Poll.until { firstResponderIsEditor(harness) && tabs.isEditorFocused })
        #expect(editorTextView(harness) === editor)
        await harness.close()
    }

    @Test func turningThePreviewOffFocusesTheEditor() async throws {
        let harness = try await make()
        let tabs = harness.workspace.editorTabs
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(harness.window.makeFirstResponder(nil), "the keyboard is nowhere in the editor")
        #expect(await Poll.until { !tabs.isEditorFocused })
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(await Poll.until { firstResponderIsEditor(harness) && tabs.isEditorFocused })
        await harness.close()
    }

    @Test func turningOffAPreviewShownAloneFocusesTheNewEditor() async throws {
        let size = NSSize(width: Layout.windowMinWidth.base, height: SnapshotRenderer.windowSize.height)
        let harness = try await make(size: size)
        let tabs = harness.workspace.editorTabs
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(await Poll.until { editorTextView(harness) == nil }, "a narrow window shows the preview alone")
        tabs.toggleMarkdownPreviewOfActiveTab()
        #expect(await Poll.until { firstResponderIsEditor(harness) && tabs.isEditorFocused })
        await harness.close()
    }
}
