import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// Brief 29B merge fix C: real key events through the real window at the branch popup's field and the discard card's
/// hidden field. ⌘↩ creates when the footer promises it. ⌘⌫ keeps its text meaning and never reaches File > Move to
/// Trash, whatever had the keyboard before the card; the item's real target is swapped for a recorder, as in
/// `ProjectSwitcherTrashRoutingTests`. When a card closes, the view that had the keyboard has it back.
@MainActor
@Suite(.serialized)
struct GitCardFieldKeyTests {
    private typealias Factory = GitStatusFactory

    private static let commandDelete = Shortcut(key: KeyEquivalent.delete.character, modifiers: [.command])
    private static let commandReturn = Shortcut(key: KeyEquivalent.return.character, modifiers: [.command])
    private static let cancel = #selector(NSResponder.cancelOperation(_:))

    private static let status = Factory.status(changes: [
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
    ], root: SnapshotProject.root)

    /// The real tree list has the keyboard on a selected row: the state in which ⌘⌫ means Move to Trash.
    private func hostedWithTreeFocused() async throws -> ProjectSwitcherWindow {
        let hosted = try await ProjectSwitcherWindow.make(gitStatus: Self.status)
        hosted.tool.project.fixture.branches.setBranches(.success(BranchSnapshotWindow.branches))
        #expect(await Poll.until {
            hosted.workspace.branchPopup.isAvailable && hosted.workspace.changes.presentation != nil
        })
        await hosted.workspace.select(SnapshotProject.selectedFile).value
        hosted.workspace.toolWindows.showAndFocus(.files)
        #expect(await Poll.until { hosted.window.firstResponder is NSTableView }, "the tree has the keyboard")
        #expect(hosted.workspace.actions.hasSelection)
        return hosted
    }

    private func openPopup(_ hosted: ProjectSwitcherWindow) async throws -> NSTextView {
        hosted.workspace.toggleBranches()
        await hosted.workspace.branchPopup.loadTask?.value
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        return try #require(hosted.fieldEditor())
    }

    private func askDiscard(_ hosted: ProjectSwitcherWindow) async throws -> NSTextView {
        let changes = hosted.workspace.changes
        changes.requestDiscard(changes.presentation?.rows(in: .unstaged) ?? [])
        await changes.waitUntilCountsLoad()
        #expect(await Poll.until { hosted.fieldEditor() != nil })
        return try #require(hosted.fieldEditor())
    }

    private func type(_ text: String, in editor: NSTextView, _ popup: BranchPopupViewModel) async {
        editor.insertText(text, replacementRange: editor.selectedRange())
        #expect(await Poll.until { popup.query == text })
    }

    private func press(_ shortcut: Shortcut, in hosted: ProjectSwitcherWindow) throws -> Bool {
        try hosted.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut))
    }

    private func expectNothingTrashed(_ hosted: ProjectSwitcherWindow, _ recorder: MenuActionRecorder) async {
        #expect(recorder.calls == 0)
        #expect(hosted.workspace.actions.pendingTrash == nil, "no Trash confirmation was asked")
        #expect(await hosted.tool.project.fixture.fileOperator.calls.isEmpty)
        #expect(await hosted.tool.project.fixture.index.calls.isEmpty)
    }

    // MARK: ⌘↩

    @Test func commandReturnCreatesWhenTheFooterPromisesIt() async throws {
        let hosted = try await hostedWithTreeFocused()
        let popup = hosted.workspace.branchPopup
        try await type("feature/new", in: openPopup(hosted), popup)
        #expect(popup.content.createRow?.isEnabled == true)
        #expect(try press(Self.commandReturn, in: hosted))
        await popup.waitUntilOperationEnds()
        #expect(hosted.tool.project.fixture.branches.calls.contains(.createBranch("feature/new")))
        await hosted.close()
    }

    @Test func commandReturnCreatesNothingForAnInvalidName() async throws {
        let hosted = try await hostedWithTreeFocused()
        let popup = hosted.workspace.branchPopup
        try await type("my new branch", in: openPopup(hosted), popup)
        #expect(popup.content.createRow?.isEnabled == false)
        #expect(try press(Self.commandReturn, in: hosted))
        await popup.waitUntilOperationEnds()
        #expect(hosted.tool.project.fixture.branches.calls == [.branches])
        await hosted.close()
    }

    // MARK: ⌘⌫

    @Test func commandDeleteInTheBranchFieldDeletesTheTextAndNeverTrashes() async throws {
        let hosted = try await hostedWithTreeFocused()
        let popup = hosted.workspace.branchPopup
        let editor = try await openPopup(hosted)
        let item = try MainMenuProbe.upToDateItem(for: Self.commandDelete)
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: item) // Enabled: only the field's claim can keep the key from it.
        defer { restore() }
        await type("old", in: editor, popup)
        #expect(try press(Self.commandDelete, in: hosted))
        #expect(popup.query.isEmpty, "delete to the start of the line")
        #expect(popup.isPresented)
        #expect(try press(Self.commandDelete, in: hosted), "an empty field still claims the key")
        await expectNothingTrashed(hosted, recorder)
        await hosted.close()
    }

    @Test func commandDeleteOnTheDiscardCardTrashesAndDiscardsNothing() async throws {
        let hosted = try await hostedWithTreeFocused()
        _ = try await askDiscard(hosted)
        let item = try MainMenuProbe.upToDateItem(for: Self.commandDelete)
        let recorder = MenuActionRecorder()
        let restore = recorder.swap(into: item)
        defer { restore() }
        #expect(try press(Self.commandDelete, in: hosted))
        #expect(hosted.workspace.changes.discardRequest != nil, "the card still asks")
        await expectNothingTrashed(hosted, recorder)
        hosted.workspace.changes.cancelDiscard()
        await hosted.workspace.changes.waitUntilIdle()
        await expectNothingTrashed(hosted, recorder)
        await hosted.close()
    }

    // MARK: The keyboard goes back

    @Test func theBranchPopupGivesTheKeyboardBack() async throws {
        let hosted = try await hostedWithTreeFocused()
        let tree = try #require(hosted.window.firstResponder as? NSTableView)
        let editor = try await openPopup(hosted)
        #expect(hosted.window.firstResponder !== tree)
        editor.doCommand(by: Self.cancel)
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(hosted.window.firstResponder === tree)
        await hosted.close()
    }

    @Test func theDiscardCardGivesTheKeyboardBack() async throws {
        let hosted = try await hostedWithTreeFocused()
        let tree = try #require(hosted.window.firstResponder as? NSTableView)
        let editor = try await askDiscard(hosted)
        #expect(hosted.window.firstResponder !== tree)
        editor.doCommand(by: Self.cancel)
        #expect(hosted.workspace.changes.discardRequest == nil)
        #expect(hosted.window.firstResponder === tree)
        await hosted.close()
    }

    /// One card replacing another hands on what the first remembered.
    @Test func theSwitcherOverTheBranchPopupGivesTheKeyboardBack() async throws {
        let hosted = try await hostedWithTreeFocused()
        let tree = try #require(hosted.window.firstResponder as? NSTableView)
        _ = try await openPopup(hosted)
        hosted.open()
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(await Poll.until { hosted.viewModel.isPresented && hosted.switcherFieldHasKeyboard() })
        hosted.viewModel.dismiss()
        #expect(hosted.window.firstResponder === tree)
        await hosted.close()
    }
}
