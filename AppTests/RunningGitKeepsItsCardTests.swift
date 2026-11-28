import AppKit
import CoreKit
@testable import Kite
import Testing

/// While git runs its card stays and no other card opens (ADR 0037): only the user's own Esc or Cancel stops a switch,
/// and a stash does not stop at all. Through the real view models in the real window.
@MainActor
@Suite(.serialized)
struct RunningGitKeepsItsCardTests: CardScenario {
    typealias Opener = CardOpener

    /// Long enough for a held command to see a cancellation (`FakeBranchService`).
    private static let cancellationWindow: Duration = .milliseconds(30)

    /// The popup on a held switch to the selected row.
    private func holdSwitch(in hosted: ProjectSwitcherWindow) async {
        await openPopup(in: hosted)
        hosted.tool.project.fixture.branches.hold(commands: true)
        hosted.workspace.branchPopup.confirm()
        #expect(hosted.workspace.branchPopup.isRunning)
    }

    /// Git was left to run, then the switch ended. Always releases first, so a regression fails and does not hang.
    private func expectGitNotStopped(in hosted: ProjectSwitcherWindow) async throws {
        let service = hosted.tool.project.fixture.branches
        let popup = hosted.workspace.branchPopup
        try await Task.sleep(for: Self.cancellationWindow)
        #expect(!service.wasCancelled, "only Esc or Cancel stops git")
        #expect(popup.isPresented, "the card stays while git runs")
        service.release()
        await popup.waitUntilOperationEnds()
        #expect(!popup.isPresented)
    }

    /// No opener stops git or shows over its card; once the switch ends the same opener works.
    @Test(arguments: Opener.allCases)
    func aRunningSwitchKeepsItsCard(opener: Opener) async throws {
        let hosted = try await hosted()
        await holdSwitch(in: hosted)
        open(opener, in: hosted)
        #expect(!isUp(opener, in: hosted))
        try await expectGitNotStopped(in: hosted)
        open(opener, in: hosted)
        #expect(isUp(opener, in: hosted))
        await hosted.close()
    }

    @Test func aRunningSwitchKeepsTheDiscardCardShut() async throws {
        let hosted = try await hosted()
        await holdSwitch(in: hosted)
        await askDiscard(in: hosted)
        #expect(hosted.workspace.changes.discardRequest == nil)
        try await expectGitNotStopped(in: hosted)
        await hosted.close()
    }

    /// ⌃⇧`, Git > Branches… and the branch button all come here: a toggle is an opener too.
    @Test func theBranchToggleLeavesARunningSwitchAlone() async throws {
        let hosted = try await hosted()
        await holdSwitch(in: hosted)
        hosted.workspace.toggleBranches()
        try await expectGitNotStopped(in: hosted)
        await hosted.close()
    }

    /// Brief 33: a tool window's key moves the keyboard like an opener, so it waits too: nothing is shown or focused
    /// while git runs. UX1-18: the key is not dropped; when git ends the last key pressed runs (before, nothing did).
    @Test func toolWindowKeysWaitForARunningSwitchAndTheLastOneRuns() async throws {
        let hosted = try await hosted()
        let toolWindows = hosted.workspace.toolWindows
        await holdSwitch(in: hosted)
        let terminalVisible = toolWindows.isTerminalVisible
        let focusRequests = toolWindows.focusRequests
        hosted.workspace.toggleToolWindow(.terminal)
        hosted.workspace.toggleToolWindow(.files)
        #expect(toolWindows.isTerminalVisible == terminalVisible)
        #expect(toolWindows.focusRequests == focusRequests, "no tool window asks for the keyboard")
        try await expectGitNotStopped(in: hosted)
        #expect(await Poll.until { toolWindows.focusRequest(for: .files) == (focusRequests[.files] ?? 0) + 1 })
        #expect(toolWindows.focusRequest(for: .terminal) == focusRequests[.terminal] ?? 0, "only the last key runs")
        #expect(toolWindows.isTerminalVisible == terminalVisible)
        #expect(!hosted.workspace.focusMoves.hasPendingMove)
        await hosted.close()
    }

    /// ⌘T and Open Terminal Here wait too: no tab opens and nothing takes the keyboard while git runs; once it ends the
    /// tab opens (UX1-18).
    @Test func aNewTerminalTabWaitsForARunningSwitchThenOpens() async throws {
        let hosted = try await hosted()
        let terminal = hosted.workspace.terminal
        #expect(await Poll.until { terminal.canCreateTab })
        await holdSwitch(in: hosted)
        let tabCount = terminal.tabs.count
        let focusRequests = hosted.workspace.toolWindows.focusRequests
        terminal.newTab()
        #expect(terminal.tabs.count == tabCount)
        #expect(hosted.workspace.toolWindows.focusRequests == focusRequests)
        try await expectGitNotStopped(in: hosted)
        #expect(await Poll.until { terminal.tabs.count == tabCount + 1 }, "the tab opens once git ended")
        #expect(hosted.workspace.toolWindows.focusRequest(for: .terminal) == (focusRequests[.terminal] ?? 0) + 1)
        await hosted.close()
    }

    /// A switch git refuses ends on a card the user must read: the key pressed meanwhile is dropped, the card stays.
    @Test func aMoveQueuedBeforeARefusedSwitchIsDropped() async throws {
        let hosted = try await hosted()
        let popup = hosted.workspace.branchPopup
        let service = hosted.tool.project.fixture.branches
        service.setSwitchFailure(.wouldOverwrite(files: ["m.txt"]))
        await holdSwitch(in: hosted)
        let focusRequests = hosted.workspace.toolWindows.focusRequests
        hosted.workspace.toggleToolWindow(.files)
        #expect(hosted.workspace.focusMoves.hasPendingMove)
        service.release()
        await popup.waitUntilOperationEnds()
        #expect(await Poll.until { !hosted.workspace.focusMoves.hasPendingMove })
        #expect(popup.isPresented, "the refused card stays")
        #expect(hosted.workspace.toolWindows.focusRequests == focusRequests, "the key was dropped")
        await hosted.close()
    }

    /// Esc keeps its meaning: git is stopped and the popup closes.
    @Test func escStillStopsARunningSwitch() async throws {
        let hosted = try await hosted()
        let service = hosted.tool.project.fixture.branches
        await holdSwitch(in: hosted)
        hosted.workspace.branchPopup.dismiss()
        #expect(!hosted.workspace.branchPopup.isPresented)
        #expect(await Poll.until { service.wasCancelled }, "git was stopped")
        service.release()
        await hosted.workspace.branchPopup.waitUntilOperationEnds()
        await hosted.close()
    }

    /// A click on the real branch button goes through `toggleBranches`: a discard still waiting for its line counts (no
    /// card yet, so no scrim over the button) is cancelled and its card never comes up over the popup.
    @Test func theBranchButtonCancelsADiscardWaitingForItsCounts() async throws {
        let hosted = try await hosted()
        let changes = hosted.workspace.changes
        let diff = hosted.tool.project.fixture.diff
        await diff.hold(true)
        changes.requestDiscard(Array(changes.presentation?.rows(in: .unstaged).prefix(1) ?? []))
        #expect(changes.discardRequest == nil)
        hosted.window.orderFront(nil)
        try clickBranchButton(in: hosted)
        let isOpen = await Poll.until { hosted.workspace.branchPopup.isPresented }
        await diff.hold(false)
        await changes.waitUntilCountsLoad()
        #expect(isOpen)
        #expect(changes.discardRequest == nil)
        await expectNothingDiscarded(in: hosted)
        await hosted.close()
    }

    private func clickBranchButton(in hosted: ProjectSwitcherWindow) throws {
        let window = hosted.window
        let button = try #require(hosted.workspace.branchPopup.buttonFrameProvider?())
        let point = NSPoint(x: button.midX, y: window.frame.height - button.midY)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            try window.sendEvent(#require(NSEvent.mouseEvent(
                with: type, location: point, modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1,
                pressure: type == .leftMouseDown ? 1 : 0
            )))
        }
    }

    /// A stash is not stopped halfway and its failure must be seen: its card stays and nothing else opens until it
    /// ends.
    @Test(arguments: Opener.allCases)
    func aRunningStashKeepsItsCard(opener: Opener) async throws {
        let hosted = try await hosted()
        let popup = hosted.workspace.branchPopup
        let service = hosted.tool.project.fixture.branches
        await refuse(in: hosted)
        service.hold(commands: true)
        popup.requestStash()
        popup.confirmStash()
        open(opener, in: hosted)
        #expect(popup.isPresented)
        #expect(!isUp(opener, in: hosted))
        service.release()
        await popup.waitUntilOperationEnds()
        #expect(!popup.isPresented)
        #expect(!service.wasCancelled)
        open(opener, in: hosted)
        #expect(isUp(opener, in: hosted))
        await hosted.close()
    }

    @Test func aRunningStashKeepsTheDiscardCardShut() async throws {
        let hosted = try await hosted()
        let popup = hosted.workspace.branchPopup
        let service = hosted.tool.project.fixture.branches
        await refuse(in: hosted)
        service.hold(commands: true)
        popup.requestStash()
        popup.confirmStash()
        await askDiscard(in: hosted)
        #expect(hosted.workspace.changes.discardRequest == nil)
        #expect(popup.isPresented)
        service.release()
        await popup.waitUntilOperationEnds()
        await hosted.close()
    }
}
