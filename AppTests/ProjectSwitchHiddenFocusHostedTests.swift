import AppKit
import CoreKit
import Foundation
@testable import Kite
import Observation
import Testing

/// Review A, M1 and M2, in the real `ProjectWindowView` holding two projects (`TwoProjectWindow`):
/// - M1: a card left open in harbor while meadow is shown gets the keyboard back when harbor is shown again (before,
///   harbor's editor took it, behind the card);
/// - M2: a tool-window key that waited for git in harbor, whose git ends while meadow is shown, never makes a view of
///   hidden harbor the window's first responder (before, harbor's invisible terminal took the keys typed in meadow).
@MainActor
@Suite(.serialized)
struct ProjectSwitchHiddenFocusHostedTests {
    /// A git command that ends when the test says (`FocusMoveQueue.isBlocked` reads it).
    @MainActor
    @Observable
    final class GitGate {
        var isRunning = true
    }

    /// Whether `responder` is a view of harbor's while harbor is hidden.
    private func isHidden(_ responder: NSResponder?) -> Bool {
        (responder as? NSView)?.isHiddenOrHasHiddenAncestor ?? false
    }

    /// Whether `responder` is harbor's editor text view (not a field editor) or harbor's terminal.
    private func isBehindTheCard(_ responder: NSResponder, in hosted: TwoProjectWindow) -> Bool {
        let isEditorText = (responder as? NSTextView).map { !$0.isFieldEditor } ?? false
        return isEditorText || responder === hosted.harborTerminal
    }

    /// The owner before the card: the editor (the review's steps) or the terminal (the first tab's).
    @Test(arguments: [true, false])
    func aCardOpenWhenTheProjectHidGetsTheKeyboardBack(editorFirst: Bool) async throws {
        let hosted = try await TwoProjectWindow.make()
        if editorFirst {
            hosted.harbor.editorTabs.focusActiveEditor()
            #expect(await Poll.until { hosted.harbor.focusMemory.owner == .editor })
        }
        hosted.harbor.showGoToLine()
        #expect(await Poll.until { hosted.focusedCardField != nil }, "Go to Line's field has the keyboard")
        let field = try #require(hosted.focusedCardField)
        let log = ProjectSwitchFocusHostedTests.ResponderLog(hosted.window)

        await hosted.showMeadow()
        // Review C m9: wait for the hide to reach the card's field (where the late focus came from), not a fixed time.
        #expect(await Poll.until { field.isHiddenOrHasHiddenAncestor }, "harbor's card field is hidden")
        #expect(await Poll.until { hosted.window.firstResponder === hosted.meadowTerminal }, "meadow's terminal")
        #expect(!log.responders.contains { isHidden($0) }, "hidden harbor's card field never took it")
        log.clear()

        await hosted.showHarbor()
        #expect(hosted.harbor.goToLine.isPresented, "the card stayed open")
        #expect(await Poll.until { hosted.focusedCardField === field }, "the card's field has the keyboard back")
        #expect(!isHidden(hosted.window.firstResponder))
        #expect(!log.responders.contains { isBehindTheCard($0, in: hosted) }, "not the editor or the terminal")
        await hosted.close()
    }

    /// The terminal key waits for git (UX1-18); git ends with meadow shown: the move does not run in hidden harbor.
    @Test(arguments: [ToolWindow.terminal, .files])
    func aKeyThatWaitedForGitNeverFocusesAHiddenProject(toolWindow: ToolWindow) async throws {
        let hosted = try await TwoProjectWindow.make()
        let gate = GitGate()
        hosted.harbor.focusMoves.isBlocked = { gate.isRunning }
        let log = ProjectSwitchFocusHostedTests.ResponderLog(hosted.window)
        hosted.harbor.toggleToolWindow(toolWindow)
        #expect(hosted.harbor.focusMoves.hasPendingMove, "the key waits for git")

        await hosted.showMeadow()
        #expect(await Poll.until { hosted.window.firstResponder === hosted.meadowTerminal }, "meadow's terminal")
        log.clear()
        let requests = hosted.harbor.toolWindows.focusRequest(for: toolWindow)
        gate.isRunning = false
        #expect(await Poll.until { !hosted.harbor.focusMoves.hasPendingMove }, "git ended")
        // Review C m9: no fixed wait for a late focus. The move asks the view for the keyboard synchronously when it
        // runs; no new request means no view of harbor's can take it later.
        #expect(hosted.harbor.toolWindows.focusRequest(for: toolWindow) == requests, "the dropped move asked nothing")
        #expect(hosted.window.firstResponder === hosted.meadowTerminal, "meadow keeps the keyboard")
        #expect(!log.responders.contains { isHidden($0) }, "no view of hidden harbor took the keyboard")
        await hosted.close()
    }
}
