import AppKit
import CoreKit
@testable import Kite
import SwiftUI
import Testing

/// The commit area in the real project window: ⌘↩ as a real key event, the Git menu's item and the amend card's keys.
@MainActor
struct CommitWindowTests {
    private typealias Factory = GitStatusFactory

    private static let status = Factory.status(
        aheadBehind: GitAheadBehind(ahead: 2, behind: 0),
        changes: [Factory.change("s.txt", index: .modified), Factory.change("m.txt", worktree: .modified)],
        root: SnapshotProject.root
    )

    private func hosted() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: false, sessions: [], gitStatus: Self.status
        )
        #expect(await Poll.until { harness.workspace.commit.isAvailable })
        harness.workspace.sidebarTab = .changes
        return harness
    }

    private func pressCommand(in harness: ToolWindowsWindow) throws -> Bool {
        try harness.window.performKeyEquivalent(with: RealKeyEvent.keyDown(for: ShortcutRegistry.commit))
    }

    private func calls(_ harness: ToolWindowsWindow) async -> [FakeGitCommitService.Call] {
        await harness.workspace.commit.waitUntilIdle()
        return await harness.project.fixture.commit.calls
    }

    private func focusField(_ harness: ToolWindowsWindow) async {
        harness.workspace.showCommitField()
        #expect(await Poll.until { harness.window.firstResponder is CommitTextView }, "the field has the keyboard")
        #expect(await Poll.until { harness.workspace.commit.isFieldFocused })
    }

    @Test func gitCommitShowsChangesAndFocusesTheField() async throws {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: false, terminalVisible: false, sessions: [], gitStatus: Self.status
        )
        #expect(await Poll.until { harness.workspace.commit.isAvailable })
        await focusField(harness)
        #expect(harness.workspace.sidebarTab == .changes)
        #expect(harness.workspace.toolWindows.isVisible(.changes))
        await harness.close()
    }

    @Test func commandReturnCommitsFromTheField() async throws {
        let harness = try await hosted()
        await focusField(harness)
        harness.workspace.commit.draft = "From the field"
        #expect(try pressCommand(in: harness))
        #expect(await calls(harness) == [.init(message: "From the field", amend: false)])
        await harness.close()
    }

    @Test func commandReturnCommitsFromTheList() async throws {
        let harness = try await hosted()
        harness.workspace.toggleToolWindow(.changes)
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow == .changes })
        harness.workspace.commit.draft = "From the list"
        #expect(await Poll
            .until { (try? pressCommand(in: harness)) == true }) // Polled: the catcher's update lands late.
        #expect(await calls(harness) == [.init(message: "From the list", amend: false)])
        await harness.close()
    }

    @Test func commandReturnIsLeftAloneElsewhere() async throws {
        let harness = try await hosted()
        harness.workspace.commit.draft = "Not from here"
        harness.workspace.editorTabs.focusActiveEditor()
        #expect(await Poll.until { harness.workspace.toolWindows.focusedToolWindow != .changes })
        #expect(try !pressCommand(in: harness))
        #expect(await calls(harness).isEmpty)
        await harness.close()
    }

    @Test func typingReachesTheDraftAndADraftReachesTheView() async throws {
        let harness = try await hosted()
        await focusField(harness)
        let view = try #require(harness.window.firstResponder as? CommitTextView)
        view.insertText("typed", replacementRange: NSRange(location: 0, length: 0))
        #expect(harness.workspace.commit.draft == "typed")
        harness.workspace.commit.draft = "set"
        #expect(await Poll.until { view.string == "set" })
        await harness.close()
    }

    @Test func theFieldGrowsToItsLimit() async throws {
        let harness = try await hosted()
        await focusField(harness)
        let model = harness.workspace.commit
        let scroll = try #require((harness.window.firstResponder as? NSView)?.enclosingScrollView)
        let start = scroll.frame.height
        model.draft = (1 ... 4).map { "line \($0)" }.joined(separator: "\n")
        #expect(await Poll.until { scroll.frame.height > start })
        let grown = scroll.frame.height
        model.draft = (1 ... 40).map { "line \($0)" }.joined(separator: "\n")
        #expect(await Poll.until { scroll.frame.height > grown })
        let meta = Layout.commitMetaHeight.base
        #expect(await Poll.until { abs(scroll.frame.height + meta - Layout.commitFieldMaxHeight.base) < 1 })
        await harness.close()
    }

    @Test func aRunningCommitLocksTheField() async throws {
        let harness = try await hosted()
        await focusField(harness)
        let view = try #require(harness.window.firstResponder as? CommitTextView)
        await harness.project.fixture.commit.hold()
        harness.workspace.commit.draft = "Subject"
        harness.workspace.commit.commit()
        #expect(await Poll.until { !view.isEditable })
        await harness.project.fixture.commit.release()
        #expect(await Poll.until { view.isEditable })
        await harness.close()
    }

    @Test func escInTheFieldGoesToTheEditor() async throws {
        let harness = try await hosted()
        await focusField(harness)
        let view = try #require(harness.window.firstResponder as? CommitTextView)
        view.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(await Poll.until { !(harness.window.firstResponder is CommitTextView) })
        await harness.close()
    }

    // MARK: Amend card

    private func askAmend(_ harness: ToolWindowsWindow) async throws -> NSTextView {
        harness.workspace.commit.toggleAmend()
        #expect(await Poll.until { harness.workspace.commit.amendCard != nil })
        #expect(await Poll.until { (harness.window.firstResponder as? NSTextView)?.delegate is FocusOnAppearTextField })
        return try #require(harness.window.firstResponder as? NSTextView)
    }

    @Test func escOnTheCardCancelsAndGivesTheKeyboardBack() async throws {
        let harness = try await hosted()
        await focusField(harness)
        harness.workspace.commit.draft = "Mine"
        let editor = try await askAmend(harness)
        editor.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        #expect(await Poll.until { harness.workspace.commit.amendCard == nil })
        #expect(await Poll.until { harness.window.firstResponder is CommitTextView })
        #expect(!harness.workspace.commit.isAmending)
        #expect(harness.workspace.commit.draft == "Mine")
        await harness.close()
    }

    @Test func returnOnTheCardDoesNothing() async throws {
        let harness = try await hosted()
        let editor = try await askAmend(harness)
        editor.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        #expect(harness.workspace.commit.amendCard != nil)
        #expect(!harness.workspace.commit.isAmending)
        harness.workspace.commit.cancelAmend()
        await harness.close()
    }

    @Test func commandReturnOnTheCardConfirmsAndCommitsNothing() async throws {
        let harness = try await hosted()
        _ = try await askAmend(harness)
        #expect(try pressCommand(in: harness))
        #expect(harness.workspace.commit.isAmending)
        #expect(await calls(harness).isEmpty, "the key confirmed; only the next press commits")
        await harness.close()
    }
}
