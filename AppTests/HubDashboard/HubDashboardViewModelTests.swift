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

    /// `typed`: Claude Code runs in the Coordinator at once; `readyLater`: it runs once the Coordinator was started.
    private func makeDashboard(typed: Bool = true, readyLater: Bool = true) -> HubDashboardViewModel {
        store.set(hub.path(percentEncoded: false), for: AppSettings.aiCoordinatorFolder)
        let calls = calls
        return HubDashboardViewModel(.init(
            store: store, reader: FakeHubDashboardReader(), watcher: watcher, live: { .none },
            now: { Date(timeIntervalSince1970: 0) },
            boardAppeared: { calls.record("board+") }, boardDisappeared: { calls.record("board-") },
            actions: HubDashboardActions(
                jump: { _ in calls.record("jump") },
                openProject: { calls.record("open \($0.lastPathComponent)") },
                startSupervisor: { launch in
                    let agent = launch.agent.map(\.rawValue) ?? "last-used"
                    let name = launch.sessionName ?? "folder-name"
                    calls.record("start \(launch.folder.lastPathComponent) \(name) \(agent)")
                },
                send: { _ in calls.record("send") },
                typeInCoordinator: { _, text in
                    calls.record("type \(text)")
                    return typed
                },
                startCoordinator: { calls.record("coordinator \($0.lastPathComponent)") },
                typeWhenCoordinatorReady: { _, text in
                    calls.record("type when ready \(text)")
                    return readyLater
                },
                report: { _, error in calls.record("report \(error)") }
            ),
            logger: Logger(subsystem: "kite.tests", category: "HubDashboardViewModelTests")
        ))
    }

    private func row(session: Bool, sessionName: String? = nil, agent: AIAgentChoice? = nil) -> HubSupervisorRow {
        HubSupervisorRow(
            name: "harbor", folder: URL(filePath: "/tmp/kite-tests/code/harbor", directoryHint: .isDirectory),
            state: .idle, doing: nil, taskID: nil, taskTitle: nil, branch: nil, updated: nil, isDirect: false,
            problem: nil, session: session ? TerminalNotificationTarget(project: hub, tab: UUID()) : nil,
            decisions: ["Relax two snapshot tolerances?"], listedSessionName: sessionName, listedAgent: agent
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

    /// Audit 0.1.10 D4: ⌃⌥⌘D outside the hub's window shows the panel in the hub and goes to the Coordinator.
    @Test func theDashboardKeyOutsideTheHubGoesToTheCoordinator() {
        let dashboard = makeDashboard()
        let harbor = URL(filePath: "/tmp/kite-tests/code/harbor", directoryHint: .isDirectory)
        #expect(dashboard.dashboardKey(from: hub) == .toggled)
        #expect(!dashboard.isShown(in: hub))
        #expect(dashboard.dashboardKey(from: harbor) == .openCoordinator)
        #expect(dashboard.isShown(in: hub), "the hub's window shows the panel when it comes forward")
        #expect(store.value(for: AppSettings.coordinatorDashboardHiddenHubs).isEmpty)
        #expect(dashboard.dashboardKey(from: harbor) == .openCoordinator, "a shown panel stays shown")
        #expect(dashboard.isShown(in: hub))
        store.set("", for: AppSettings.aiCoordinatorFolder)
        dashboard.refreshHubFolder()
        #expect(dashboard.dashboardKey(from: harbor) == .openCoordinator, "no hub: the introduction asks for one")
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

    @Test func answerWithoutARunningCoordinatorStartsItThenTypesTheDraft() async {
        let dashboard = makeDashboard(typed: false)
        await dashboard.perform(.answer, on: row(session: true), bundle: .main, locale: Locale(identifier: "en"))
        #expect(calls.values.count == 3)
        #expect(calls.values.first?.hasPrefix("type ") == true)
        #expect(calls.values.dropFirst().first == "coordinator Kite Hub")
        let typed = calls.values.last ?? ""
        #expect(typed.hasPrefix("type when ready ") && typed.contains("Relax two snapshot tolerances?"))
        #expect(!typed.contains("\n"))
    }

    @Test func aCoordinatorThatIsNotReadyInTimeIsReported() async {
        let dashboard = makeDashboard(typed: false, readyLater: false)
        await dashboard.perform(.answer, on: row(session: true), bundle: .main, locale: Locale(identifier: "en"))
        #expect(calls.values.dropFirst().first == "coordinator Kite Hub")
        #expect(calls.values.last == "report \(HubDashboardError.coordinatorNotRunning)")
    }

    @Test func aRunningCoordinatorIsNotStartedAgain() async {
        let dashboard = makeDashboard(typed: true)
        await dashboard.perform(.answer, on: row(session: true), bundle: .main, locale: Locale(identifier: "en"))
        #expect(!calls.values.contains { $0.hasPrefix("coordinator") || $0.hasPrefix("type when ready") })
    }

    @Test func startSupervisorUsesTheListedSessionNameAndAgent() async {
        let dashboard = makeDashboard()
        let listed = row(session: false, sessionName: "harbor-sup", agent: .codex)
        await dashboard.perform(.start, on: listed, bundle: .main, locale: .current)
        await dashboard.perform(.start, on: row(session: false), bundle: .main, locale: .current)
        #expect(calls.values == ["start harbor harbor-sup codex", "start harbor folder-name last-used"])
    }

    @Test func theOtherActionsGoThroughTheirFlows() async {
        let dashboard = makeDashboard()
        for action in [HubDashboardAction.jump, .send, .open] {
            await dashboard.perform(action, on: row(session: true), bundle: .main, locale: .current)
        }
        await dashboard.perform(.start, on: row(session: false), bundle: .main, locale: .current)
        #expect(calls.values == ["jump", "send", "open harbor", "start harbor folder-name last-used"])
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
