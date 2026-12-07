import CoreKit
import Foundation
@testable import Kite
import SwiftUI
import Testing

/// Step 51: the menu bar's status item controller on a fake host. The setting adds and removes the item (also when
/// it changes through the view model, as Settings → General does), the icon follows the sessions' state, a click
/// toggles the panel, opening refreshes the clock, a row click closes the panel then opens its tab, a close by the
/// host (Esc, a click outside) leaves the panel closed.
@MainActor
struct MenuBarStatusItemControllerTests {
    @MainActor
    private final class Harness {
        let source = FakeMenuBarSessionSource()
        let store = FakeSettingsStore()
        let host = FakeMenuBarStatusItemHost()
        let opened = CallRecorder<TerminalNotificationTarget>()
        let appOpens = CallRecorder<Void>()
        var now = ContinuousClock.now
        private(set) var contents = 0

        func make() -> MenuBarStatusItemController {
            let viewModel = MenuBarSessionsViewModel(
                source: source, store: store, clock: { [unowned self] in now }, frontProject: { nil },
                openTarget: { [opened] in opened.record($0) }, openApp: { [appOpens] in appOpens.record(()) },
                startDetection: {}
            )
            return MenuBarStatusItemController(viewModel: viewModel, host: host, appName: "Kite") { [unowned self] _ in
                contents += 1
                return AnyView(EmptyView())
            }
        }
    }

    private let harbor = URL(filePath: "/Developer/harbor", directoryHint: .isDirectory)

    private func facts(_ state: TerminalAgentState, bell: Bool = false) -> MenuBarProjectFacts {
        let tab = MenuBarTabFacts(
            tabID: UUID(), title: "fix the login", agent: .claude, agentState: state, bellMarked: bell,
            stateSince: nil, seenSince: nil
        )
        return MenuBarProjectFacts(url: harbor, name: "harbor", agentTabs: [tab])
    }

    @Test func theSettingAddsAndRemovesTheItem() async {
        let harness = Harness()
        let controller = harness.make()
        #expect(!harness.host.isItemInstalled, "nothing before start")
        controller.start()
        #expect(harness.host.isItemInstalled, "on by default")
        #expect(harness.host.image == .menuBarIdle)
        controller.viewModel.isShown = false // What the Settings switch writes.
        #expect(await waitUntil { !harness.host.isItemInstalled })
        #expect(!harness.store.value(for: AppSettings.menuBarShowsSessions))
        controller.viewModel.isShown = true
        #expect(await waitUntil { harness.host.isItemInstalled })
        #expect(harness.host.installs == 2)
    }

    @Test func hiddenAtLaunchNoItem() {
        let harness = Harness()
        harness.store.set(false, for: AppSettings.menuBarShowsSessions)
        let controller = harness.make()
        controller.start()
        #expect(!harness.host.isItemInstalled)
        controller.togglePanel()
        #expect(!harness.host.isPanelShown, "no item, no panel")
    }

    @Test func theIconFollowsTheSessions() async {
        let harness = Harness()
        let controller = harness.make()
        controller.start()
        #expect(harness.host.accessibilityLabel == MenuBarSessionText.iconLabel(.empty, appName: "Kite"))
        harness.source.menuBarProjects = [facts(.working(progress: nil))]
        #expect(await waitUntil { harness.host.image == .menuBarWorking })
        harness.source.menuBarProjects = [facts(.needsAttention)]
        #expect(await waitUntil { harness.host.image == .menuBarAttention })
        let snapshot = controller.viewModel.snapshot
        #expect(harness.host.accessibilityLabel == MenuBarSessionText.iconLabel(snapshot, appName: "Kite"))
        harness.source.menuBarProjects = [facts(.idle, bell: true)]
        #expect(await waitUntil { harness.host.image == .menuBarAttention }, "a bell mark needs you")
        harness.source.menuBarProjects = []
        #expect(await waitUntil { harness.host.image == .menuBarIdle })
    }

    @Test func aClickTogglesThePanelAndOpeningRefreshesTheClock() {
        let harness = Harness()
        let controller = harness.make()
        controller.start()
        let later = harness.now + Timing.menuBarSessionsRefresh
        harness.now = later
        harness.host.click()
        #expect(harness.host.isPanelShown)
        #expect(controller.viewModel.now == later, "the rows' times are current when it opens")
        #expect(harness.contents == 1)
        harness.host.click()
        #expect(!harness.host.isPanelShown)
        harness.host.click()
        #expect(harness.host.panelShows == 2)
        #expect(harness.contents == 2, "fresh content on each open")
    }

    @Test func aRowClickClosesThePanelThenOpensItsTab() throws {
        let harness = Harness()
        harness.source.menuBarProjects = [facts(.idle)]
        let controller = harness.make()
        controller.start()
        harness.host.click()
        let row = try #require(controller.viewModel.snapshot.rows.first)
        controller.actions.open(row)
        #expect(!harness.host.isPanelShown)
        #expect(harness.opened.values == [row.target])
        harness.host.click()
        controller.actions.openApp()
        #expect(!harness.host.isPanelShown)
        #expect(harness.appOpens.count == 1)
    }

    @Test func escOrAClickOutsideClosesIt() {
        let harness = Harness()
        let controller = harness.make()
        controller.start()
        harness.host.click()
        harness.host.dismiss() // Esc, or a click outside.
        #expect(!harness.host.isPanelShown)
        harness.host.click()
        #expect(harness.host.isPanelShown, "one click opens it again")
    }

    @Test func turningTheSettingOffClosesAnOpenPanel() async {
        let harness = Harness()
        let controller = harness.make()
        controller.start()
        harness.host.click()
        controller.viewModel.isShown = false
        #expect(await waitUntil { !harness.host.isItemInstalled })
        #expect(!harness.host.isPanelShown)
    }

    @Test func rowsChangingWhileOpenRefitThePanel() async {
        let harness = Harness()
        let controller = harness.make()
        controller.start()
        harness.host.click()
        let before = harness.host.contentChanges
        harness.source.menuBarProjects = [facts(.working(progress: 40))]
        #expect(await waitUntil { harness.host.contentChanges > before })
    }

    @Test func thePanelIsPlacedUnderTheItemInsideTheScreen() {
        let screen = CGRect(x: 0, y: 0, width: 1440, height: 900)
        let size = CGSize(width: 320, height: 200)
        let middle = MenuBarPanelPlacement.frame(
            size: size, below: CGRect(x: 700, y: 876, width: 24, height: 24), screen: screen
        )
        #expect(middle.midX == 712)
        #expect(middle.maxY == 876 - Layout.menuBarPanelGap)
        let nearEdge = MenuBarPanelPlacement.frame(
            size: size, below: CGRect(x: 1410, y: 876, width: 24, height: 24), screen: screen
        )
        #expect(nearEdge.maxX == screen.maxX - Layout.menuBarPanelScreenMargin)
    }

    /// The size the panel is placed by: zero once put it half off the screen.
    @Test func thePanelsContentReportsItsSize() {
        let content = EmptyView().frame(width: Layout.menuBarPanelWidth.base, height: 200)
        let host = MenuBarSessionsHostingView(rootView: AnyView(content))
        #expect(host.fittingSize == CGSize(width: Layout.menuBarPanelWidth.base, height: 200))
        let panel = MenuBarSessionsPanel()
        panel.contentView = host
        #expect(host.fittingSize.width == Layout.menuBarPanelWidth.base)
    }

    @Test func aClickOnTheItemIsToldFromOneElsewhere() {
        let item = CGRect(x: 700, y: 876, width: 60, height: 24)
        #expect(MenuBarPanelPlacement.isOnItem(CGPoint(x: 730, y: 900), item: item), "at the screen's top edge")
        #expect(MenuBarPanelPlacement.isOnItem(CGPoint(x: 700, y: 880), item: item))
        #expect(!MenuBarPanelPlacement.isOnItem(CGPoint(x: 761, y: 880), item: item))
        #expect(!MenuBarPanelPlacement.isOnItem(CGPoint(x: 730, y: 870), item: item))
        #expect(!MenuBarPanelPlacement.isOnItem(CGPoint(x: 730, y: 880), item: nil))
    }
}
