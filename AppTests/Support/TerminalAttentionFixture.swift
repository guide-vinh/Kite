import CoreKit
import Foundation
@testable import Kite
import os

/// One terminal panel of fake sessions reporting to a `TerminalAttentionCenter` over a fake poster and Dock badge,
/// with a fake clock and a fake timer for both the stale checks and the notification flushes (nothing sleeps).
@MainActor
final class TerminalAttentionFixture {
    /// Scheduled actions; `advance(_:)` runs the due ones.
    @MainActor
    final class Timer {
        var now = ContinuousClock.now
        private var actions: [(at: ContinuousClock.Instant, action: @MainActor () -> Void)] = []

        var pendingCount: Int {
            actions.count
        }

        func schedule(_ delay: Duration, _ action: @escaping @MainActor () -> Void) {
            actions.append((now + delay, action))
        }

        /// Moves the clock by `step` and runs every action due by then, in time order.
        func advance(_ step: Duration) {
            now += step
            let due = actions.filter { $0.at <= now }.sorted { $0.at < $1.at }
            actions.removeAll { $0.at <= now }
            due.forEach { $0.action() }
        }
    }

    let terminal: TerminalTabsViewModel
    let sessions: [FakeTerminalSession]
    let poster: FakeLocalNotificationPoster
    let badge = FakeDockBadge()
    let center: TerminalAttentionCenter
    let timer = Timer()
    let store: FakeSettingsStore

    /// `count` tabs, the first selected; the setting on unless `enabled` is false.
    init(count: Int, enabled: Bool = true, status: LocalNotificationAuthorization = .authorized) async {
        let fixture = TerminalTestFixture()
        store = fixture.settings
        store.set(enabled, for: AppSettings.terminalNotifiesInBackground)
        sessions = (0 ..< count).map { _ in FakeTerminalSession(title: "tab") }
        fixture.sessionProvider.queued = sessions
        poster = FakeLocalNotificationPoster(status: status)
        center = TerminalAttentionCenter(
            poster: poster, badge: badge, store: store, logger: Logger(subsystem: "kite.tests", category: "attention")
        )
        await fixture.loader.load()
        terminal = fixture.makeViewModel()
        terminal.connectAttention(center)
        await terminal.activate()
        for _ in 1 ..< count {
            terminal.newTab()
        }
        let timer = timer
        center.clock = { timer.now }
        center.schedule = { timer.schedule($0, $1) }
        terminal.agentHooks.clock = { timer.now }
        terminal.agentHooks.schedule = { timer.schedule($0, $1) }
        if let first = terminal.tabs.first {
            terminal.select(id: first.id)
        }
    }

    func state(_ index: Int) -> TerminalAgentState {
        terminal.tabs[index].agentState
    }

    /// Waits for the last post's task (the poster is asked for permission first).
    func posted() async -> [LocalNotificationRequest] {
        await center.lastPost?.value
        return poster.posted
    }
}
