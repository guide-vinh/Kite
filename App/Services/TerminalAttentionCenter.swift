import AppKit
import CoreKit
import Foundation
import os

/// Background notifications for the terminal (step 50 W4), one per app: every project's terminal panel reports here
/// when a tab the user does not see asks for them (`TerminalTabsViewModel+AgentState`), and the Dock badge counts such
/// tabs while Kite is inactive.
///
/// Only while Settings → Shell → Notify in the background is on, and only when macOS allows it (the switch stays on
/// but inert when it does not). At most one notification per tab per `Timing.terminalNotificationInterval`
/// (`TerminalNotificationThrottle`); one tab's notification replaces its last one, and is removed once the tab is
/// seen or closed. A click goes to `onOpen` (`TerminalNotificationRouter`). Never logs notification text.
@MainActor
final class TerminalAttentionCenter {
    /// Whether Kite is the active app; followed from AppKit once `startObservingActivation()` ran.
    private(set) var isAppActive: Bool
    /// The clicked notification's tab, or `nil` when its `userInfo` names none.
    var onOpen: (@MainActor (TerminalNotificationTarget?) -> Void)?
    /// Runs `action` after `delay` (the throttle's flush); replaced in tests.
    var schedule: @MainActor (Duration, @escaping @MainActor () -> Void) -> Void = { delay, action in
        Task {
            // A cancelled sleep only ends the wait early; nothing cancels it, and the flush checks the time itself.
            try? await Task.sleep(for: delay)
            action()
        }
    }

    var clock: @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now }
    /// The last post's task (tests await it).
    private(set) var lastPost: Task<Void, Never>?

    private let poster: any LocalNotificationPosting
    private let badge: any DockBadgeShowing
    private let store: any SettingsStore
    private let logger: Logger
    private var throttle = TerminalNotificationThrottle<PendingNotification>()
    private var terminals: [WeakTerminals] = []
    private var activationObservers: [NSObjectProtocol] = []

    /// What a held notification needs to be posted later.
    struct PendingNotification: Sendable, Equatable {
        let target: TerminalNotificationTarget
        let content: TerminalNotificationContent
    }

    private struct WeakTerminals {
        weak var terminal: TerminalTabsViewModel?
    }

    init(
        poster: any LocalNotificationPosting, badge: any DockBadgeShowing, store: any SettingsStore, logger: Logger,
        isAppActive: Bool = true
    ) {
        self.poster = poster
        self.badge = badge
        self.store = store
        self.logger = logger
        self.isAppActive = isAppActive
        poster.setResponseHandler { [weak self] userInfo in
            self?.onOpen?(TerminalNotificationTarget(userInfo: userInfo))
        }
    }

    var isEnabled: Bool {
        store.value(for: AppSettings.terminalNotifiesInBackground)
    }

    /// The long-command threshold (Settings → Shell), clamped to its range.
    var longCommandThreshold: Duration {
        let range = Limits.terminalLongCommandSecondsRange
        let seconds = store.value(for: AppSettings.terminalLongCommandSeconds)
        return .seconds(min(max(seconds, range.lowerBound), range.upperBound))
    }

    /// A project's terminal panel reports here from now on (held weakly).
    func register(_ terminal: TerminalTabsViewModel) {
        terminals.removeAll { $0.terminal == nil || $0.terminal === terminal }
        terminals.append(WeakTerminals(terminal: terminal))
    }

    /// Follows Kite's activation from AppKit (called once a window appears; never in tests).
    func startObservingActivation() {
        guard activationObservers.isEmpty else {
            return
        }
        let center = NotificationCenter.default
        for (name, active) in [
            (NSApplication.didBecomeActiveNotification, true), (NSApplication.didResignActiveNotification, false),
        ] {
            activationObservers.append(center.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.setAppActive(active) }
            })
        }
        setAppActive(NSApp.isActive)
    }

    /// Kite became active or inactive: the tabs in view are seen now; the badge shows only while inactive.
    func setAppActive(_ active: Bool) {
        isAppActive = active
        if active {
            liveTerminals.forEach { $0.appDidBecomeActive() }
        }
        refreshBadge()
    }

    /// `event` in tab `tab` of the project at `project`, which the user does not see.
    func report(_ event: TerminalAttentionEvent, tab: UUID, project: URL, tabTitle: String) {
        guard isEnabled else {
            return
        }
        let target = TerminalNotificationTarget(project: project, tab: tab)
        let content = TerminalNotificationContent(
            event: event, projectName: project.lastPathComponent, tabTitle: tabTitle
        )
        let pending = PendingNotification(target: target, content: content)
        switch throttle.offer(pending, for: tab, now: clock()) {
        case .postNow:
            post(pending)
        case let .folded(flushAfter?):
            schedule(flushAfter) { [weak self] in self?.flush(tab) }
        case .folded(flushAfter: nil):
            break // A flush is already scheduled; it posts this, the latest.
        }
    }

    /// The tab is seen: its notification goes, and a held one is dropped.
    func tabSeen(_ tab: UUID) {
        throttle.dropPending(for: tab)
        poster.removeNotifications(identifiers: [TerminalNotificationTarget.identifier(of: tab)])
    }

    func tabClosed(_ tab: UUID) {
        throttle.forget(tab)
        poster.removeNotifications(identifiers: [TerminalNotificationTarget.identifier(of: tab)])
        refreshBadge()
    }

    /// Recounts the tabs that need the user; the badge shows the count only while Kite is inactive and the setting
    /// is on.
    func refreshBadge() {
        let count = liveTerminals.reduce(0) { $0 + $1.tabsNeedingAttention }
        badge.show(count: isEnabled && !isAppActive ? count : 0)
    }

    private var liveTerminals: [TerminalTabsViewModel] {
        terminals.compactMap(\.terminal)
    }

    private func flush(_ tab: UUID) {
        if let pending = throttle.takeDue(for: tab, now: clock()) {
            post(pending)
        }
    }

    private func post(_ pending: PendingNotification) {
        let poster = poster
        let logger = logger
        let request = LocalNotificationRequest(
            identifier: pending.target.identifier, title: pending.content.title, subtitle: pending.content.subtitle,
            body: pending.content.body, userInfo: pending.target.userInfo
        )
        lastPost = Task {
            guard await poster.authorizationStatus() == .authorized else {
                return // Denied or never asked: the switch is inert (its row says so).
            }
            do {
                try await poster.post(request)
            } catch {
                // A background aid: the tab's own mark still shows; only the case is logged, never the text.
                logger.error("Terminal notification not shown: \(String(describing: error), privacy: .public)")
            }
        }
    }
}
