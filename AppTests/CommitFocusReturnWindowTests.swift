import AppKit
import CoreKit
@testable import Kite
import Testing

/// UX1-17 in the real project window (fakes only): the terminal has the keyboard, the message field takes it, a commit
/// succeeds: the terminal has it again (before the fix it stayed in the emptied field). With the terminal hidden in
/// between, the keyboard goes to the fallback (the editor). A failed commit keeps it in the field.
@MainActor
@Suite(.serialized)
struct CommitFocusReturnWindowTests {
    private static let status = GitStatusFactory.status(
        changes: [GitStatusFactory.change("s.txt", index: .modified)], root: SnapshotProject.root
    )

    private func hosted() async throws -> ToolWindowsWindow {
        let harness = try await ToolWindowsWindow.make(
            sidebarVisible: true, terminalVisible: true, sessions: [FakeTerminalSession(view: FocusableView())],
            gitStatus: Self.status
        )
        #expect(await Poll.until {
            harness.workspace.commit.isAvailable && !harness.workspace.terminal.tabs.isEmpty
                && harness.editorFrame() != nil
        })
        harness.workspace.sidebarTab = .changes
        return harness
    }

    /// The terminal takes the keyboard, then the field takes it from the terminal (Git > Commit…).
    private func focusFieldFromTerminal(_ harness: ToolWindowsWindow) async throws -> NSView {
        let terminal = try #require(harness.workspace.terminal.selectedTab?.hostedView)
        #expect(harness.window.makeFirstResponder(terminal))
        harness.workspace.showCommitField()
        #expect(await Poll.until { harness.window.firstResponder is CommitTextView }, "the field has the keyboard")
        #expect(await Poll.until { harness.workspace.commit.isFieldFocused })
        return terminal
    }

    private func commit(_ harness: ToolWindowsWindow, message: String) async {
        harness.workspace.commit.draft = message
        harness.workspace.commit.commit()
        await harness.workspace.commit.waitUntilIdle()
    }

    @Test func aSuccessfulCommitGivesTheKeyboardBackToTheTerminal() async throws {
        let harness = try await hosted()
        let terminal = try await focusFieldFromTerminal(harness)
        await commit(harness, message: "Subject")
        #expect(harness.workspace.commit.draft.isEmpty, "it was committed")
        #expect(await Poll.until { harness.window.firstResponder === terminal }, "the terminal has the keyboard")
        #expect(!harness.workspace.commit.isFieldFocused)
        await harness.close()
    }

    @Test func aSuccessfulCommitWithTheTerminalHiddenFocusesTheEditor() async throws {
        let harness = try await hosted()
        _ = try await focusFieldFromTerminal(harness)
        harness.workspace.toolWindows.hide(.terminal)
        await commit(harness, message: "Subject")
        let contentView = try #require(harness.window.contentView)
        #expect(await Poll.until { harness.window.firstResponder === HostedEditor.firstTextView(in: contentView) })
        await harness.close()
    }

    @Test func aFailedCommitKeepsTheKeyboardInTheField() async throws {
        let harness = try await hosted()
        await harness.project.fixture.commit.setFailure(.commitFailed(output: "hook said no"))
        _ = try await focusFieldFromTerminal(harness)
        await commit(harness, message: "Subject")
        #expect(harness.workspace.commit.failure != nil)
        #expect(harness.window.firstResponder is CommitTextView, "the field keeps the keyboard")
        #expect(harness.workspace.commit.draft == "Subject")
        await harness.close()
    }
}
