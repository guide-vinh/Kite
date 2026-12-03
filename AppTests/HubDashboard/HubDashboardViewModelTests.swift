import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// HUBV2: the dashboard's view model: the hub's window only, visibility per hub and width remembered, reading while a
/// panel is visible and again on a watched change, and the actions through their flows (a draft typed, never sent).
@MainActor
struct HubDashboardViewModelTests {
    private let store = FakeSettingsStore()
    private let watcher = FakeFileWatcher()
    private let hub = HubDashboardFixtures.hub
    private let calls = CallRecorder<String>()

    private func makeDashboard(typed: Bool = true) -> HubDashboardViewModel {
        store.set(hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        let calls = calls
        return HubDashboardViewModel(.init(
            store: store, reader: FakeHubDashboardReader(), watcher: watcher, live: { .none },
            now: { Date(timeIntervalSince1970: 0) },
            boardAppeared: { calls.record("board+") }, boardDisappeared: { calls.record("board-") },
            actions: HubDashboardActions(
                jump: { _ in calls.record("jump") },
                openProject: { calls.record("open \($0.lastPathComponent)") },
                startSupervisor: { calls.record("start \($0.lastPathComponent)") },
                send: { _ in calls.record("send") },
                typeInCoordinator: { _, text in
                    calls.record("type \(text)")
                    return typed
                },
                report: { _, error in calls.record("report \(error)") }
            ),
            logger: Logger(subsystem: "kite.tests", category: "HubDashboardViewModelTests")
        ))
    }

    private func row(session: Bool) -> HubSupervisorRow {
        HubSupervisorRow(
            name: "harbor", folder: URL(filePath: "/tmp/kite-tests/code/harbor", directoryHint: .isDirectory),
            state: .idle, doing: nil, taskID: nil, taskTitle: nil, branch: nil, updated: nil, isDirect: false,
            problem: nil, session: session ? TerminalNotificationTarget(project: hub, tab: UUID()) : nil,
            decisions: ["Relax two snapshot tolerances?"]
        )
    }

    @Test func onlyTheHubIsTheHub() {
        let dashboard = makeDashboard()
        #expect(dashboard.isHub(hub))
        #expect(dashboard.isHub(URL(filePath: "/tmp/kite-tests/Kite Hub")))
        #expect(!dashboard.isHub(URL(filePath: "/tmp/kite-tests/code/harbor")))
        store.set("", for: AppSettings.aiCoordinatorFolder)
        dashboard.refreshHubFolder()
        #expect(!dashboard.isHub(hub))
    }

    @Test func visibilityIsRememberedPerHub() {
        let dashboard = makeDashboard()
        let other = URL(filePath: "/tmp/kite-tests/Other Hub", directoryHint: .isDirectory)
        #expect(dashboard.isShown(in: hub))
        dashboard.toggle(in: hub)
        #expect(!dashboard.isShown(in: hub))
        #expect(dashboard.isShown(in: other))
        #expect(store.value(for: AppSettings.coordinatorDashboardHiddenHubs) == [hub.standardizedFileURL])
        #expect(!makeDashboard().isShown(in: hub))
        dashboard.toggle(in: hub)
        #expect(dashboard.isShown(in: hub))
    }

    @Test func theWidthIsClampedAndStoredAtTheEndOfADrag() {
        let dashboard = makeDashboard()
        #expect(dashboard.preferredWidth == Layout.hubDashboardDefaultWidth)
        dashboard.resize(to: 9000)
        #expect(dashboard.preferredWidth == Layout.hubDashboardMaxWidth)
        #expect(store.value(for: AppSettings.coordinatorDashboardWidth) == Double(Layout.hubDashboardDefaultWidth))
        dashboard.commitWidth()
        #expect(store.value(for: AppSettings.coordinatorDashboardWidth) == Double(Layout.hubDashboardMaxWidth))
    }

    @Test func readsWhileVisibleAndAgainOnAWatchedChange() async {
        let root = hub.appending(path: "x")
        let reader = FakeHubDashboardReader(roots: [hub, root])
        let dashboard = makeDashboardWith(reader)
        #expect(reader.reads.isEmpty)
        dashboard.panelAppeared()
        #expect(await Poll.until { dashboard.sources != nil && watcher.roots.count == 2 })
        #expect(calls.values == ["board+"])
        watcher.send(FileChangeEvent(directories: [root], gitMetadataChanged: false, requiresRescan: false), to: root)
        #expect(await Poll.until { reader.reads.count == 2 })
        dashboard.panelDisappeared()
        #expect(calls.values == ["board+", "board-"])
        #expect(await Poll.until { watcher.terminatedCount == 2 })
    }

    @Test func aFailedWatchIsShownAndRefreshTriesAgain() async {
        watcher.setFailure(.watchFailed(hub))
        let reader = FakeHubDashboardReader(roots: [hub])
        let dashboard = makeDashboardWith(reader)
        dashboard.panelAppeared()
        #expect(await Poll.until { dashboard.watchFailed })
        watcher.setFailure(nil)
        dashboard.refresh()
        #expect(!dashboard.watchFailed)
        #expect(await Poll.until { watcher.roots == [hub] })
        dashboard.panelDisappeared()
    }

    @Test func answerTypesADraftAndNeverSends() async {
        let dashboard = makeDashboard()
        let english = Bundle.main
        await dashboard.perform(.answer, on: row(session: true), bundle: english, locale: Locale(identifier: "en"))
        #expect(calls.values.count == 1)
        #expect(calls.values.first?.hasPrefix("type ") == true)
        #expect(calls.values.first?.contains("Relax two snapshot tolerances?") == true)
        #expect(calls.values.first?.contains("\n") == false)
        #expect(dashboard.selectedRowID == "harbor")
    }

    @Test func answerWithoutARunningCoordinatorIsReported() async {
        let dashboard = makeDashboard(typed: false)
        await dashboard.perform(.answer, on: row(session: true), bundle: .main, locale: Locale(identifier: "en"))
        #expect(calls.values.last == "report \(HubDashboardError.coordinatorNotRunning)")
    }

    @Test func theOtherActionsGoThroughTheirFlows() async {
        let dashboard = makeDashboard()
        for action in [HubDashboardAction.jump, .send, .open] {
            await dashboard.perform(action, on: row(session: true), bundle: .main, locale: .current)
        }
        await dashboard.perform(.start, on: row(session: false), bundle: .main, locale: .current)
        #expect(calls.values == ["jump", "send", "open harbor", "start harbor"])
    }

    private func makeDashboardWith(_ reader: FakeHubDashboardReader) -> HubDashboardViewModel {
        store.set(hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        let calls = calls
        return HubDashboardViewModel(.init(
            store: store, reader: reader, watcher: watcher, live: { .none }, now: { Date() },
            boardAppeared: { calls.record("board+") }, boardDisappeared: { calls.record("board-") },
            actions: .none, logger: Logger(subsystem: "kite.tests", category: "HubDashboardViewModelTests")
        ))
    }
}
