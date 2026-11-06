import AppKit
@testable import Kite
import SwiftUI
import Testing

/// ⌘⌫ with the project switcher open must never reach File > Move to Trash or the editor's Delete Line, whatever had
/// the
/// keyboard when the card opened. Real key events through the real window: the field takes the key in the view pass of
/// `NSWindow.performKeyEquivalent`, before AppKit offers it to the main menu.
///
/// A hosted test app is not the active app, so SwiftUI never publishes `\.fileTreeActions` to the real menu here (Move
/// to Trash stays disabled whatever the focus). What is asserted instead: the router's inputs read from the real focus
/// before and after the card opened, the real item, and the key's real path.
@MainActor
struct ProjectSwitcherTrashRoutingTests {
    private typealias Fixture = ProjectSwitcherFixture
    private static let commandDelete = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])

    /// The real tree list has the keyboard, on a selected row (the state in which ⌘⌫ means Move to Trash).
    private func focusTree(_ hosted: ProjectSwitcherWindow) async {
        await hosted.workspace.select(SnapshotProject.selectedFile).value
        hosted.workspace.toolWindows.showAndFocus(.files)
        #expect(await Poll.until { hosted.window.firstResponder is NSTableView }, "the tree has the keyboard")
        #expect(hosted.workspace.actions.hasSelection)
    }

    private func routerAllowsTrash(_ hosted: ProjectSwitcherWindow) -> Bool {
        TrashCommandRouter.isEnabled(
            treeFocused: hosted.window.firstResponder is NSTableView,
            terminalFocused: false,
            editorFocused: hosted.window.firstResponder is NSTextView,
            hasSelection: hosted.workspace.actions.hasSelection,
            switcherOpen: hosted.viewModel.isPresented
        )
    }

    @Test func treeFocusedCardOpenedCommandDeleteRemovesTheRecentAndNeverTrashes() async throws {
        let hosted = try await ProjectSwitcherWindow.make()
        await focusTree(hosted)
        #expect(routerAllowsTrash(hosted), "before the card ⌘⌫ means Move to Trash")
        hosted.open()
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        #expect(!routerAllowsTrash(hosted))
        let item = try MainMenuProbe.upToDateItem(for: Self.commandDelete)
        #expect(!item.isEnabled, "no enabled item matches the key")

        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: item)
        defer { restore() }
        hosted.viewModel.moveSelection(by: 4)
        #expect(hosted.viewModel.selectedRow?.url == Fixture.gone)
        #expect(try hosted.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        #expect(hosted.fixture.source.removed == [Fixture.gone])
        #expect(recorder.calls == 0)
        #expect(hosted.workspace.actions.pendingTrash == nil, "no Trash confirmation was asked")
        await hosted.close()
    }

    @Test func withAQueryTheKeyDeletesTheTextAndStillNeverReachesTheMenu() async throws {
        let hosted = try await ProjectSwitcherWindow.make()
        await focusTree(hosted)
        hosted.open()
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        let editor = try #require(hosted.fieldEditor())
        editor.insertText("old", replacementRange: editor.selectedRange())
        #expect(await Poll.until { hosted.viewModel.query == "old" })
        #expect(try hosted.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        #expect(hosted.viewModel.query.isEmpty, "delete to the start of the line")
        #expect(hosted.fixture.source.removed.isEmpty)
        #expect(hosted.workspace.actions.pendingTrash == nil)
        await hosted.close()
    }

    /// JetBrains' Delete Line is ⌘⌫ in the focused editor: with the card open the editor no longer has the keyboard.
    @Test func editorFocusedCardOpenedCommandDeleteLeavesTheEditorText() async throws {
        let hosted = try await ProjectSwitcherWindow.make(keymap: ShortcutRegistry.keymap(for: .jetBrains))
        let contentView = try #require(hosted.window.contentView)
        #expect(await Poll.until { HostedEditor.firstTextView(in: contentView) != nil })
        let textView = try #require(HostedEditor.firstTextView(in: contentView))
        #expect(hosted.window.makeFirstResponder(textView))
        let text = textView.string
        #expect(!text.isEmpty)
        hosted.open()
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        hosted.viewModel.moveSelection(by: 3)
        #expect(hosted.viewModel.selectedRow?.url == Fixture.site)
        #expect(try hosted.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: Self.commandDelete)))
        #expect(textView.string == text, "no line was deleted")
        #expect(hosted.fixture.source.removed == [Fixture.site])
        await hosted.close()
    }

    @Test func otherCardsLeaveTheKeyEquivalentAlone() {
        let field = FocusOnAppearTextField(string: "")
        #expect(!field.claimsCommandDelete)
    }

    @Test func routerDisablesMoveToTrashWhileTheSwitcherIsOpen() {
        #expect(!TrashCommandRouter.isEnabled(
            treeFocused: true, terminalFocused: false, editorFocused: false, hasSelection: true, switcherOpen: true
        ), "even if SwiftUI's focus state still says the tree has the keyboard")
    }
}
