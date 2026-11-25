import Foundation
@testable import Kite
import Testing

/// G5 review: closing the worktree's project before Remove Worktree… never waits forever. A window that never starts
/// its close guard (a window record without an AppKit window) ends in `.notClosed` after the bound; once the guard
/// started, the user's own answers are not timed.
@MainActor
struct WorktreeProjectCloserTests {
    private static let project = URL(filePath: "/work/Kite-worktrees/ai-session-1", directoryHint: .isDirectory)
    /// Short, so the bound passes quickly in the test; the app uses `Timing.worktreeCloseGuardStartLimit`.
    private static let testLimit: Duration = .milliseconds(50)
    /// Longer than `testLimit`: an answer given this late still counts once the guard started.
    private static let slowAnswer: Duration = .milliseconds(200)

    private final class Recorder {
        var requested: [URL] = []
        var closedDirectly: [URL] = []
    }

    private let recorder = Recorder()

    private func closer(
        answer: WorkspaceCloseAnswer?, hasWindow: Bool = true, onRequest: @escaping @MainActor () -> Void = {}
    ) -> WorktreeProjectCloser {
        let recorder = recorder
        return WorktreeProjectCloser(
            answer: { _ in answer },
            hasWindow: { _ in hasWindow },
            requestClose: { url in
                recorder.requested.append(url)
                onRequest()
            },
            closeWorkspace: { recorder.closedDirectly.append($0) },
            startLimit: Self.testLimit
        )
    }

    @Test func theAppBoundIsTheNamedConstant() {
        let closer = WorktreeProjectCloser(
            answer: { _ in nil }, hasWindow: { _ in false }, requestClose: { _ in }, closeWorkspace: { _ in }
        )
        #expect(closer.startLimit == Timing.worktreeCloseGuardStartLimit)
    }

    @Test func aProjectThatIsNotOpenCountsAsClosed() async {
        #expect(await closer(answer: nil).close(Self.project) == .closed)
        #expect(recorder.requested.isEmpty)
    }

    @Test func aWorkspaceWithoutAWindowIsClosedDirectly() async {
        #expect(await closer(answer: WorkspaceCloseAnswer(), hasWindow: false).close(Self.project) == .closed)
        #expect(recorder.closedDirectly == [Self.project])
        #expect(recorder.requested.isEmpty)
    }

    @Test(arguments: [true, false])
    func theGuardsAnswerIsPassedOn(closes: Bool) async {
        let answer = WorkspaceCloseAnswer()
        let closer = closer(answer: answer) {
            answer.guardStarted()
            answer.report(closes)
        }
        #expect(await closer.close(Self.project) == (closes ? .closed : .cancelled))
        #expect(recorder.requested == [Self.project])
    }

    @Test func aWindowThatNeverAnswersEndsInNotClosedAfterTheBound() async {
        let answer = WorkspaceCloseAnswer()
        #expect(await closer(answer: answer).close(Self.project) == .notClosed)
        #expect(recorder.closedDirectly.isEmpty, "nothing is closed behind the window's back")
        answer.report(true) // A late answer after the bound goes nowhere (and does not crash a resumed wait).
    }

    @Test func theUsersOwnAnswerIsNotTimed() async {
        let answer = WorkspaceCloseAnswer()
        let closer = closer(answer: answer) {
            answer.guardStarted()
            Task { @MainActor in
                do {
                    try await Task.sleep(for: Self.slowAnswer)
                } catch {
                    Issue.record("the slow answer's wait was cancelled")
                }
                answer.report(true)
            }
        }
        #expect(await closer.close(Self.project) == .closed)
    }
}
