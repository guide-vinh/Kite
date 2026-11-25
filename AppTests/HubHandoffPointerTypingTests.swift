import CoreKit
import Foundation
@testable import Kite
import Testing

/// G9: the pointer line goes into the coordinator tab only as a paste at Claude Code's prompt, never with Return, never
/// at a shell prompt or into another program (`typeCoordinatorPointer`); and the wait tries again until Claude Code
/// runs there or the limit passes (`HubHandoffPointerWait`).
@MainActor
struct HubHandoffPointerTypingTests {
    private static let line = "claude --name agent-tong"
    private static let pointer = "Read the handoff file '/Kite Hub/handoffs/a.md' and take over that task."
    private let fixture = TerminalTestFixture()

    @Test func itIsPastedWithoutReturnWhileClaudeCodeRuns() async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let session = try #require(fixture.session(of: viewModel.coordinatorTab))
        session.foregroundActivityResult = .running(processNames: ["claude"], includesClaude: true)
        #expect(await viewModel.typeCoordinatorPointer(Self.pointer))
        #expect(session.insertedTexts == [Self.pointer], "a paste: no Return")
        #expect(session.typedLines.isEmpty)
    }

    @Test(arguments: [
        TerminalForegroundActivity.idle,
        .running(processNames: ["vim"]),
        .running(processNames: ["codex"], includesCodex: true),
    ])
    func nothingIsTypedAtAShellOrIntoAnotherProgram(activity: TerminalForegroundActivity) async throws {
        let viewModel = await fixture.makeActivatedViewModel()
        await viewModel.startCoordinatorSession(line: Self.line)
        let session = try #require(fixture.session(of: viewModel.coordinatorTab))
        session.foregroundActivityResult = activity
        #expect(await !viewModel.typeCoordinatorPointer(Self.pointer))
        #expect(session.insertedTexts.isEmpty)
    }

    @Test func withoutACoordinatorTabNothingIsTyped() async {
        let viewModel = await fixture.makeActivatedViewModel()
        viewModel.openTab(workingDirectory: nil)
        let session = fixture.session(of: viewModel.selectedTab)
        session?.foregroundActivityResult = .running(processNames: ["claude"], includesClaude: true)
        #expect(await !viewModel.typeCoordinatorPointer(Self.pointer))
        #expect(session?.insertedTexts.isEmpty == true, "an ordinary Claude Code tab is not the coordinator")
    }

    @Test func theWaitTriesAgainUntilItTypes() async {
        var attempts = 0
        let wait = HubHandoffPointerWait(limit: .seconds(5), poll: .milliseconds(1))
        let typed = await wait.type {
            attempts += 1
            return attempts == 3
        }
        #expect(typed)
        #expect(attempts == 3)
    }

    @Test func theWaitGivesUpAfterTheLimit() async {
        var attempts = 0
        let wait = HubHandoffPointerWait(limit: .milliseconds(20), poll: .milliseconds(5))
        let typed = await wait.type {
            attempts += 1
            return false
        }
        #expect(!typed)
        #expect(attempts >= 2, "at once, then again")
    }
}
