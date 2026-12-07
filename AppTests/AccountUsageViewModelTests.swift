import CoreKit
import Foundation
@testable import Kite
import os
import Testing

/// When the account usage is read and judged: only while the icon is shown, at the interval or at the next reset, and
/// the Settings switch that hides the number.
@MainActor
struct AccountUsageViewModelTests {
    @MainActor
    private final class Harness {
        let store = FakeSettingsStore()
        let reader = FakeAccountUsageReader(AccountUsageSample.normal.usage)
        let pauses = OSAllocatedUnfairLock<[Duration]>(initialState: [])
        var now = AccountUsageSample.now

        /// Each pause is recorded and then never ends.
        func make() -> AccountUsageViewModel {
            AccountUsageViewModel(
                store: store,
                reader: reader,
                clock: { [unowned self] in now },
                sleep: { [pauses] pause in
                    pauses.withLock { $0.append(pause) }
                    try await Task.sleep(for: .seconds(3600))
                }
            )
        }
    }

    @Test func itReadsOnlyWhileTheIconIsShown() async {
        let harness = Harness()
        let usage = harness.make()
        #expect(harness.reader.reads == 0)
        usage.setReading(true)
        usage.setReading(true)
        #expect(await waitUntil { harness.pauses.withLock(\.count) == 1 })
        #expect(harness.reader.reads == 1, "turning it on twice starts one loop")
        #expect(usage.numbers.map(\.percent) == [62])
        usage.setReading(false)
        usage.setReading(true)
        #expect(await waitUntil { harness.reader.reads == 2 })
        usage.setReading(false)
    }

    @Test func theIconsSettingStartsAndStopsTheReading() async {
        let harness = Harness()
        harness.store.set(false, for: AppSettings.menuBarShowsSessions)
        let menuBar = MenuBarSessionsViewModel(
            source: FakeMenuBarSessionSource(), store: harness.store, usage: harness.make(), frontProject: { nil },
            openTarget: { _ in }, openApp: {}, startDetection: {}
        )
        menuBar.refresh()
        #expect(harness.reader.reads == 0)
        menuBar.isShown = true
        #expect(await waitUntil { harness.reader.reads == 1 })
        menuBar.refresh() // The panel opened.
        #expect(await waitUntil { harness.reader.reads == 2 })
        menuBar.isShown = false
    }

    @Test func theNextReadIsNoLaterThanTheNextReset() async {
        let harness = Harness()
        let usage = harness.make()
        await usage.refresh()
        #expect(usage.pauseBeforeNextRead == Timing.accountUsageRefresh)
        let reset = AccountUsageSample.time(hour: 16, minute: 40)
        harness.now = reset - 4
        #expect(usage.pauseBeforeNextRead == .seconds(4))
        harness.now = reset
        #expect(usage.pauseBeforeNextRead == Timing.accountUsageRefresh, "the week is days away")
        await usage.refresh()
        #expect(usage.numbers.isEmpty, "the 5-hour value is not shown past its window")
        #expect(usage.accounts.first?.window(.week)?.percent == 38)
    }

    @Test func theSwitchHidesTheNumberAndIsRemembered() async {
        let harness = Harness()
        let usage = harness.make()
        await usage.refresh()
        #expect(usage.showsNumber, "on by default")
        usage.showsNumber = false
        #expect(usage.numbers.isEmpty)
        #expect(usage.accounts.count == 1, "the panel still shows it")
        #expect(!harness.make().showsNumber, "after a relaunch")
    }

    @Test func theStatusItemFollowsTheUsage() async {
        let harness = Harness()
        let usage = harness.make()
        let host = FakeMenuBarStatusItemHost()
        let controller = MenuBarStatusItemController(viewModel: MenuBarSessionsViewModel(
            source: FakeMenuBarSessionSource(), store: harness.store, usage: usage, frontProject: { nil },
            openTarget: { _ in }, openApp: {}, startDetection: {}
        ), host: host, appName: "Kite") { _ in fatalError("the panel stays closed") }
        controller.start()
        #expect(await waitUntil { host.content?.segments.count == 1 })
        harness.reader.setUsage(AccountUsageSample.bothNear.usage)
        await usage.refresh()
        #expect(await waitUntil { host.content?.segments.count == 3 })
        usage.showsNumber = false
        #expect(await waitUntil { host.content?.segments.isEmpty == true })
        controller.viewModel.isShown = false
    }
}
