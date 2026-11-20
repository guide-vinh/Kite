import CoreKit
import Foundation
@testable import Kite
import Testing

/// Step 51: the menu bar's view model over a fake source and clock: a row click hands its target, New AI Session goes
/// to the front project (off without one), the setting (on by default) and the poller start when shown.
@MainActor
struct MenuBarSessionsViewModelTests {
    @MainActor
    private final class Harness {
        let source = FakeMenuBarSessionSource()
        let store = FakeSettingsStore()
        let opened = CallRecorder<TerminalNotificationTarget>()
        let appOpens = CallRecorder<Void>()
        let detectionStarts = CallRecorder<Void>()
        var front: URL?
        var now = ContinuousClock.now

        func make() -> MenuBarSessionsViewModel {
            MenuBarSessionsViewModel(
                source: source, store: store, clock: { [unowned self] in now },
                frontProject: { [unowned self] in front }, openTarget: { [opened] in opened.record($0) },
                openApp: { [appOpens] in appOpens.record(()) },
                startDetection: { [detectionStarts] in detectionStarts.record(()) }
            )
        }
    }

    private let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private func facts(state: TerminalAgentState) -> MenuBarProjectFacts {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "fix", agent: .claude, agentState: state, bellMarked: false, stateSince: nil,
            seenSince: nil
        )
        return MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [tab])
    }

    @Test func theSnapshotAndIconFollowTheSource() {
        let harness = Harness()
        let model = harness.make()
        #expect(model.snapshot.isEmpty)
        #expect(model.iconState == .idle)
        harness.source.menuBarProjects = [facts(state: .working(progress: nil))]
        #expect(model.iconState == .working)
        #expect(model.snapshot.rows.map(\.title) == ["fix"])
    }

    @Test func aRowClickHandsItsTarget() throws {
        let harness = Harness()
        harness.source.menuBarProjects = [facts(state: .idle)]
        let model = harness.make()
        let row = try #require(model.snapshot.rows.first)
        model.open(row)
        #expect(harness.opened.values == [TerminalNotificationTarget(project: harbor, tab: row.tabID)])
    }

    @Test func newSessionGoesToTheFrontProject() {
        let harness = Harness()
        let model = harness.make()
        #expect(!model.canStartNewSession, "no project window")
        model.newAISession()
        #expect(harness.source.started.isEmpty)

        harness.front = harbor
        #expect(!model.canStartNewSession, "its terminal cannot start one")
        harness.source.startable = [harbor]
        #expect(model.canStartNewSession)
        model.newAISession()
        #expect(harness.source.started == [harbor])
        #expect(harness.appOpens.count == 1, "Kite comes forward to show it")
        model.openKite()
        #expect(harness.appOpens.count == 2)
    }

    @Test func theSettingIsOnByDefaultAndRemembered() {
        let harness = Harness()
        let model = harness.make()
        #expect(model.isShown)
        #expect(harness.detectionStarts.count == 1, "shown at launch: detection starts")
        model.isShown = false
        #expect(!harness.store.value(for: AppSettings.menuBarShowsSessions))
        model.refresh()
        #expect(harness.detectionStarts.count == 1, "hidden: nothing starts")
        #expect(!harness.make().isShown)
        #expect(harness.detectionStarts.count == 1, "hidden at launch")
        model.isShown = true
        #expect(harness.store.value(for: AppSettings.menuBarShowsSessions))
        #expect(harness.detectionStarts.count == 2, "turned on")
        model.refresh()
        #expect(harness.detectionStarts.count == 3, "each refresh asks again (idempotent start)")
    }

    @Test func refreshMovesTheClock() {
        let harness = Harness()
        let model = harness.make()
        let later = harness.now + Timing.menuBarSessionsRefresh
        harness.now = later
        #expect(model.now != later)
        model.refresh()
        #expect(model.now == later)
    }
}
