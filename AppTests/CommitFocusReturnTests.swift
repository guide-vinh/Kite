import CoreKit
@testable import Kite
import Testing

/// UX1-17: a commit that succeeds from the focused message field gives the keyboard back to the view the field took it
/// from, else to the focus fallback; a failed commit, or a field that lost the keyboard meanwhile, moves nothing.
@MainActor
struct CommitFocusReturnTests: CommitScenario {
    /// Records the field's give-back (answering `givesBack`) and the fallback.
    @MainActor
    private final class Recorder {
        var givesBack = true
        private(set) var events: [String] = []

        func install(on model: CommitViewModel) {
            model.returnFieldFocus = { [weak self] in
                self?.events.append("give back")
                return self?.givesBack ?? false
            }
            model.focusFallback = { [weak self] in
                self?.events.append("fallback")
            }
        }
    }

    @Test func aSuccessGivesTheKeyboardBackToThePreviousOwner() async {
        let (_, workspace) = await started()
        let recorder = Recorder()
        recorder.install(on: workspace.commit)
        workspace.commit.isFieldFocused = true
        await commit(workspace.commit, message: "Subject")
        #expect(recorder.events == ["give back"])
    }

    @Test func aSuccessWithThePreviousOwnerGoneUsesTheFallback() async {
        let (_, workspace) = await started()
        let recorder = Recorder()
        recorder.givesBack = false
        recorder.install(on: workspace.commit)
        workspace.commit.isFieldFocused = true
        await commit(workspace.commit, message: "Subject")
        #expect(recorder.events == ["give back", "fallback"])
    }

    @Test func aSuccessAfterTheFieldLostTheKeyboardMovesNothing() async {
        let (_, workspace) = await started()
        let recorder = Recorder()
        recorder.install(on: workspace.commit)
        workspace.commit.isFieldFocused = false
        await commit(workspace.commit, message: "Subject")
        #expect(recorder.events.isEmpty)
    }

    @Test func aFailureKeepsTheKeyboardInTheField() async {
        let (_, workspace) = await started { await $0.setFailure(.commitFailed(output: "hook said no")) }
        let recorder = Recorder()
        recorder.install(on: workspace.commit)
        workspace.commit.isFieldFocused = true
        await commit(workspace.commit, message: "Subject")
        #expect(workspace.commit.failure != nil)
        #expect(recorder.events.isEmpty)
        #expect(workspace.commit.draft == "Subject")
    }

    /// The workspace wires the fallback to the tool windows' chain: with an editor-less window, the terminal.
    @Test func theWorkspaceFallbackIsTheToolWindowsChain() async {
        let (_, workspace) = await started()
        let terminalRequests = workspace.toolWindows.focusRequest(for: .terminal)
        workspace.commit.returnFieldFocus = { false }
        workspace.commit.isFieldFocused = true
        await commit(workspace.commit, message: "Subject")
        #expect(workspace.toolWindows.focusRequest(for: .terminal) == terminalRequests + 1)
    }
}
