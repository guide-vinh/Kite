import CoreKit
import Foundation
@testable import Kite
import Testing

/// Session baselines (G2, FR-GIT-21, `TerminalTabsViewModel+SessionBaseline`) over fake sessions and a scripted
/// snapshot service: taken on New AI Session and on a hand-started agent, the command's wait and its limit, and the
/// "taken after the start" mark.
@MainActor
struct AISessionBaselineTests {
    private let fixture = TerminalTestFixture()
    private let snapshots = FakeGitSnapshotService()
    /// Long enough that a test only passes it on purpose.
    private static let longLimit: Duration = .seconds(60)

    private func makeViewModel(limit: Duration = longLimit) async -> TerminalTabsViewModel {
        let viewModel = await fixture.makeActivatedViewModel()
        let snapshots = snapshots
        viewModel.baselineHooks.snapshotter = { snapshots }
        viewModel.baselineHooks.holdLimit = limit
        return viewModel
    }

    private func baseline(of tab: TerminalTab?) async -> AISessionBaseline? {
        _ = await Poll.until { tab?.sessionBaseline?.baseline != nil }
        return tab?.sessionBaseline?.baseline
    }

    @Test func newAISessionTakesTheBaselineOfTheProjectRootBeforeTyping() async throws {
        await snapshots.setSnapshot(.success(GitSnapshot(
            tree: FakeGitSnapshotService.tree("c"),
            excluded: [GitSnapshotExclusion(path: GitRepositoryPath("big.bin"), reason: .tooLarge(bytes: 9))]
        )))
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        let tab = viewModel.selectedTab
        let baseline = try #require(await baseline(of: tab))
        #expect(baseline.tree == FakeGitSnapshotService.tree("c"))
        #expect(baseline.excluded == [GitSnapshotExclusion(
            path: GitRepositoryPath("big.bin"),
            reason: .tooLarge(bytes: 9)
        )])
        #expect(baseline.folder == fixture.projectRoot)
        #expect(!baseline.takenAfterStart)
        #expect(await snapshots.snapshotFolders == [fixture.projectRoot])
        #expect(fixture.session(of: tab)?.typesStartupCommand == true)
    }

    /// The command is held while the snapshot runs, and typed as soon as it lands.
    @Test func theCommandWaitsForTheSnapshot() async throws {
        await snapshots.hold()
        let viewModel = await makeViewModel()
        let start = Task { await viewModel.startAISession() }
        #expect(await Poll.until { await snapshots.isWaiting })
        let session = try #require(fixture.session(of: viewModel.selectedTab))
        #expect(session.isStartupCommandHeld)
        #expect(viewModel.selectedTab?.sessionBaseline == .pending)
        await snapshots.release()
        await start.value
        #expect(session.startupCommandReleases == [true])
        #expect(await baseline(of: viewModel.selectedTab)?.takenAfterStart == false)
    }

    /// A snapshot slower than the limit lets the command go; when it lands it is marked "taken after the start".
    @Test func aSlowSnapshotDoesNotHoldTheCommandPastTheLimitAndIsMarked() async throws {
        await snapshots.hold()
        let viewModel = await makeViewModel(limit: .milliseconds(20))
        await viewModel.startAISession()
        let tab = viewModel.selectedTab
        let session = try #require(fixture.session(of: tab))
        #expect(session.startupCommandReleases == [true])
        #expect(tab?.sessionBaseline == .pending)
        await snapshots.release()
        #expect(await baseline(of: tab)?.takenAfterStart == true)
    }

    @Test func aToolThatIsNotFoundLeavesNoBaseline() async {
        fixture.aiToolLocator.result = .notFound
        await snapshots.hold()
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        let tab = viewModel.selectedTab
        #expect(tab?.sessionBaseline == nil)
        await snapshots.release()
        try? await Task.sleep(for: .milliseconds(20)) // `try?`: only lets the dropped snapshot land.
        #expect(tab?.sessionBaseline == nil, "a snapshot that lands later is dropped")
    }

    @Test(arguments: [
        (GitError.notARepository, AISessionBaselineFailure.notARepository),
        (GitError.snapshotTooLarge(fileCount: 9, totalBytes: 9), AISessionBaselineFailure.tooLarge),
        (GitError.snapshotStorageFailed, AISessionBaselineFailure.failed(.snapshotStorageFailed)),
    ])
    func aFailedSnapshotIsRecorded(error: GitError, failure: AISessionBaselineFailure) async {
        await snapshots.setSnapshot(.failure(error))
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        let tab = viewModel.selectedTab
        #expect(await Poll.until { tab?.sessionBaseline == .failed(failure) })
        #expect(fixture.session(of: tab)?.typesStartupCommand == true, "the session starts all the same")
    }

    /// No snapshot service (git not available yet): no baseline, and the command is typed as before.
    @Test func withoutAServiceNoBaselineIsTaken() async {
        let viewModel = await makeViewModel()
        viewModel.baselineHooks.snapshotter = { nil }
        await viewModel.startAISession()
        let tab = viewModel.selectedTab
        #expect(await Poll.until { tab?.sessionBaseline == nil })
        #expect(fixture.session(of: tab)?.typesStartupCommand == true)
    }

    // MARK: Started by hand

    @Test func anAgentStartedByHandGetsABaselineMarkedAfterTheStart() async throws {
        let viewModel = await makeViewModel()
        let tab = try #require(viewModel.selectedTab)
        #expect(tab.sessionBaseline == nil)
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        #expect(await baseline(of: tab)?.takenAfterStart == true)
        #expect(await snapshots.snapshotFolders.count == 1)
    }

    /// A New AI Session tab keeps the baseline from its start when the probe then sees its agent.
    @Test func aTabWithABaselineKeepsItWhenItsAgentIsSeen() async throws {
        let viewModel = await makeViewModel()
        await viewModel.startAISession()
        let tab = try #require(viewModel.selectedTab)
        let first = try #require(await baseline(of: tab))
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["claude"])])
        viewModel.noteForegroundActivity([])
        viewModel.noteForegroundActivity([TerminalBusyTab(tabID: tab.id, title: "", processNames: ["codex"])])
        #expect(tab.sessionBaseline == .ready(first))
        #expect(await snapshots.snapshotFolders.count == 1)
    }
}
