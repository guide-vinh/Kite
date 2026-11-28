import CoreKit
import Foundation
@testable import Kite
import Testing

/// The toast is the only place a commit's success shows, and VoiceOver is told exactly once, in the toast's words.
@MainActor
struct CommitSuccessAnnouncementTests: CommitScenario {
    @Test func aCommitIsAnnouncedOnceWithTheToastsText() async throws {
        let (fixture, workspace) = await started()
        await commit(workspace.commit, message: "feat(git): branch popup\n\nBody")
        let shown = try #require(workspace.commit.success)
        let text = shown.text(locale: Locale(identifier: "en"))
        #expect(text == "Committed a9f3c1e · feat(git): branch popup")
        #expect(fixture.announcer.announcements == [text], "the test process runs in English")
    }

    @Test func eachCommitIsAnnouncedOnce() async {
        let (fixture, workspace) = await started()
        await commit(workspace.commit, message: "First")
        await commit(workspace.commit, message: "Second")
        #expect(fixture.announcer.announcements == [
            "Committed a9f3c1e · First", "Committed a9f3c1e · Second",
        ])
    }

    @Test func aRejectedCommitIsNotAnnounced() async {
        let (fixture, workspace) = await started()
        await fixture.commit.setFailure(.commitFailed(output: "hook said no"))
        await commit(workspace.commit, message: "Subject")
        #expect(workspace.commit.failure != nil)
        #expect(fixture.announcer.announcements.isEmpty)
    }

    /// A refresh after the commit shows the toast's state again: it must not speak twice.
    @Test func aRefreshDoesNotAnnounceAgain() async {
        let (fixture, workspace) = await started()
        await commit(workspace.commit, message: "Subject")
        workspace.git.requestRefresh()
        await workspace.git.waitUntilIdle()
        #expect(fixture.announcer.announcements.count == 1)
    }
}
