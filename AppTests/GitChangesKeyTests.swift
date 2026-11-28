import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The Changes list's keys as real key events in the real project window (fakes only): keys go through the window
/// (`NSWindow.sendEvent`), as in `ToolWindowsFocusTests`; `RealKeyEvent` never posts anything.
@MainActor
struct GitChangesKeyTests {
    private typealias Factory = GitStatusFactory

    private static let status = Factory.status(changes: [
        Factory.change("s.txt", index: .modified),
        Factory.change("m.txt", worktree: .modified),
        Factory.change("n.txt", worktree: .modified),
        Factory.change("u.txt", worktree: .untracked, kind: .untracked),
    ], root: SnapshotProject.root)

    private func id(_ path: String, _ section: GitSectionKind) -> GitChangeRowID {
        GitChangeRowID(section: section, path: GitRepositoryPath(path))
    }

    /// The window with the Changes list focused and `selection` selected.
    private func focused(selecting selection: Set<GitChangeRowID>) async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: Self.status
        )
        #expect(await Poll.until { harness.workspace.git.changedFileCount > 0 })
        harness.workspace.toggleToolWindow(.changes)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .changes }, "list focused")
        harness.workspace.changes.userSelected(selection)
        return harness
    }

    private func press(_ shortcut: Shortcut, in harness: ToolWindowsWindow) throws {
        try harness.window.sendEvent(RealKeyEvent.keyDown(for: shortcut))
    }

    private func pressEquivalent(_ shortcut: Shortcut, in harness: ToolWindowsWindow) throws -> Bool {
        try harness.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: shortcut))
    }

    /// The card's hidden field has the keyboard, not the editor behind the card.
    private func hasFieldFocus(_ harness: ToolWindowsWindow) -> Bool {
        (harness.window.firstResponder as? NSTextView)?.delegate is FocusOnAppearTextField
    }

    @Test func spaceStagesTheSelectedRow() async throws {
        let harness = try await focused(selecting: [id("m.txt", .unstaged)])
        try press(ShortcutRegistry.toggleStaged, in: harness)
        await harness.workspace.changes.waitUntilIdle()
        #expect(await harness.project.fixture.index.calls == [.stage([GitRepositoryPath("m.txt")])])
        await harness.close()
    }

    @Test func backspaceAsksAndEscAndReturnLeaveEverything() async throws {
        let harness = try await focused(selecting: [id("u.txt", .untracked)])
        let model = harness.workspace.changes
        // Esc and ↩ as AppKit delivers them to the field's editor (`BranchPopupWindowTests`).
        let answers = [#selector(NSResponder.cancelOperation(_:)), #selector(NSResponder.insertNewline(_:))]
        for answer in answers {
            try press(ShortcutRegistry.discardChanges, in: harness)
            #expect(await Poll.until { model.discardRequest != nil })
            #expect(await Poll.until { hasFieldFocus(harness) }, "the card's field has the keyboard")
            let editor = try #require(harness.window.firstResponder as? NSTextView)
            editor.doCommand(by: answer)
            #expect(await Poll.until { model.discardRequest == nil }, "\(answer)")
            #expect(
                await Poll.until { harness.window.firstResponder is NSTableView },
                "the keyboard goes back to the list"
            )
        }
        await model.waitUntilIdle()
        #expect(await harness.project.fixture.fileOperator.calls.isEmpty)
        #expect(await harness.project.fixture.index.calls.isEmpty)
        await harness.close()
    }

    @Test func spaceBehindTheCardDoesNothing() async throws {
        let harness = try await focused(selecting: [id("u.txt", .untracked)])
        let model = harness.workspace.changes
        try press(ShortcutRegistry.discardChanges, in: harness)
        #expect(await Poll.until { hasFieldFocus(harness) })
        try press(ShortcutRegistry.toggleStaged, in: harness)
        await model.waitUntilIdle()
        #expect(await harness.project.fixture.index.calls.isEmpty)
        #expect(model.discardRequest != nil)
        model.cancelDiscard()
        await harness.close()
    }

    @Test func commandASelectsTheSectionNotTheList() async throws {
        let harness = try await focused(selecting: [id("m.txt", .unstaged)])
        #expect(try pressEquivalent(ShortcutRegistry.selectAll, in: harness))
        #expect(harness.workspace.changes.selection == [id("m.txt", .unstaged), id("n.txt", .unstaged)])
        await harness.close()
    }

    @Test func commandAElsewhereIsLeftAlone() async throws {
        let harness = try await focused(selecting: [id("m.txt", .unstaged)])
        harness.window.makeFirstResponder(nil)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow != .changes })
        _ = try pressEquivalent(ShortcutRegistry.selectAll, in: harness)
        #expect(harness.workspace.changes.selection == [id("m.txt", .unstaged)])
        await harness.close()
    }

    @Test func returnOpensTheSelectedFile() async throws {
        let harness = try await focused(selecting: [id("m.txt", .unstaged)])
        harness.workspace.select(nil)
        try press(ShortcutRegistry.openChange, in: harness)
        let file = SnapshotProject.root.appending(path: "m.txt", directoryHint: .notDirectory)
        #expect(await Poll.until { harness.workspace.selection == file })
        await harness.close()
    }

    @Test func theKeysAreTheListsOwn() {
        #expect(ChangesKeyAction.keys == [.space, .delete, Shortcut.pressedDelete, .return])
        #expect(ChangesKeyAction.action(key: .space, modifiers: []) == .toggleStaged)
        #expect(ChangesKeyAction.action(key: .delete, modifiers: []) == .discard)
        #expect(ChangesKeyAction.action(key: Shortcut.pressedDelete, modifiers: []) == .discard)
        #expect(ChangesKeyAction.action(key: .return, modifiers: []) == .open)
        #expect(ChangesKeyAction.action(key: .delete, modifiers: .command) == nil)
    }
}
