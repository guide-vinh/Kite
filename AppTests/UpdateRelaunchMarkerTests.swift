import CoreKit
import Foundation
@testable import Kite
import Testing

/// AUTORESUME: the one-shot "relaunched after an update" marker: built only from tabs running an agent, applied only
/// after an update (another build, recent), removed at the first launch that reads it, taken once per project; and the
/// updater's relaunch callback reaching the composition root's hook.
@MainActor
struct UpdateRelaunchMarkerTests {
    private let alpha = URL(filePath: "/projects/alpha", directoryHint: .isDirectory)
    private let beta = URL(filePath: "/projects/beta", directoryHint: .isDirectory)
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)

    @Test func theMarkerNamesOnlyTabsRunningAnAgent() throws {
        let marker = try #require(UpdateRelaunchMarker.make(
            projects: [(alpha, [.claude, nil, .codex]), (beta, [nil])], build: "0.1.9 (12)", now: now
        ))
        #expect(marker.entries == [
            .init(project: alpha, tabIndex: 0, agentKind: "claude"),
            .init(project: alpha, tabIndex: 2, agentKind: "codex"),
        ])
        #expect(marker.build == "0.1.9 (12)")
        #expect(UpdateRelaunchMarker.make(projects: [(alpha, [nil, nil])], build: "1", now: now) == nil)
    }

    @Test func theMarkerAppliesOnlyToAnotherRecentBuild() throws {
        let marker = try #require(UpdateRelaunchMarker.make(projects: [(alpha, [.claude])], build: "1", now: now))
        let maxAge = Timing.updateResumeMarkerMaxAge
        #expect(marker.isApplicable(currentBuild: "2", now: now.addingTimeInterval(5), maxAge: maxAge))
        #expect(!marker.isApplicable(currentBuild: "1", now: now, maxAge: maxAge), "no update was installed")
        #expect(!marker.isApplicable(currentBuild: "2", now: now.addingTimeInterval(maxAge + 1), maxAge: maxAge))
        #expect(!marker.isApplicable(currentBuild: "2", now: now.addingTimeInterval(-1), maxAge: maxAge))
    }

    @Test func recordWritesTheMarkerAndConsumeRemovesItOnce() {
        let store = FakeSettingsStore()
        UpdateRelaunchResumes.record([(alpha, [nil, .claude])], store: store, build: "1", now: now)
        #expect(store.value(for: AppSettings.updateRelaunchMarker)?.entries.count == 1)
        let first = UpdateRelaunchResumes.consume(store: store, currentBuild: "2", now: now.addingTimeInterval(3))
        #expect(store.value(for: AppSettings.updateRelaunchMarker) == nil, "one-shot: removed at once")
        #expect(first.take(project: alpha) == [.init(project: alpha, tabIndex: 1, agentKind: "claude")])
        #expect(first.take(project: alpha).isEmpty, "each project takes its tabs once")
        let second = UpdateRelaunchResumes.consume(store: store, currentBuild: "2", now: now)
        #expect(second.take(project: alpha).isEmpty, "a second launch finds nothing")
    }

    @Test func aMarkerThatDoesNotApplyIsRemovedAndResumesNothing() {
        let store = FakeSettingsStore()
        UpdateRelaunchResumes.record([(alpha, [.claude])], store: store, build: "1", now: now)
        let resumes = UpdateRelaunchResumes.consume(store: store, currentBuild: "1", now: now)
        #expect(store.value(for: AppSettings.updateRelaunchMarker) == nil)
        #expect(resumes.take(project: alpha).isEmpty)
    }

    @Test func recordWithoutAgentsRemovesAStaleMarker() {
        let store = FakeSettingsStore()
        UpdateRelaunchResumes.record([(alpha, [.claude])], store: store, build: "1", now: now)
        UpdateRelaunchResumes.record([(alpha, [nil]), (beta, [])], store: store, build: "1", now: now)
        #expect(store.value(for: AppSettings.updateRelaunchMarker) == nil)
    }

    @Test func takeMatchesTheProjectFolderOnly() {
        let resumes = UpdateRelaunchResumes(entries: [
            .init(project: alpha, tabIndex: 0, agentKind: "claude"),
            .init(project: beta, tabIndex: 3, agentKind: "codex"),
        ])
        #expect(resumes.take(project: URL(filePath: "/projects/beta/")).map(\.tabIndex) == [3])
        #expect(resumes.take(project: alpha).map(\.tabIndex) == [0])
    }

    @Test func theUpdaterRelaunchReachesTheHook() {
        let checker = FakeUpdateChecker()
        let updates = UpdatesViewModel(store: FakeSettingsStore(), checker: checker)
        var calls = 0
        updates.willRelaunchForUpdate = { calls += 1 }
        checker.simulateRelaunchForUpdate()
        #expect(calls == 1)
    }

    @Test func theSettingIsOnByDefaultAndStored() {
        let store = FakeSettingsStore()
        let settings = GeneralSettingsViewModel(store: store)
        #expect(settings.resumesAgentsAfterUpdate)
        settings.resumesAgentsAfterUpdate = false
        #expect(!store.value(for: AppSettings.resumesAgentsAfterUpdate))
    }
}
