import CoreKit
import Foundation
import Observation

/// The menu bar's AI sessions (step 51): what the icon and its popover show, and their actions. One instance app-wide,
/// owned by the composition root.
///
/// **Following changes:** `snapshot` and `iconState` are computed from the source on every read, and the source
/// (`WorkspaceRegistry`) is observable down to each tab's agent state, bell mark and the panel's agent tab ids, which
/// the rail poller's rounds write only on a change. So a SwiftUI view, or `withObservationTracking` around
/// `iconState`, follows opens, closes, detection rounds and state changes with no timer and no copy to keep in sync.
/// Only the clock is stored: `now` moves on `refresh()` (the popover opening, and its `Timing.menuBarSessionsRefresh`
/// tick while open), so the rows' times update once a minute and nothing ticks while the popover is closed.
///
/// Detection needs the rail poller; `startDetection` (its idempotent `start()`) is called when shown: at init, when
/// the setting turns on, and on each `refresh()`, so the menu bar works before any rail has appeared.
@MainActor
@Observable
final class MenuBarSessionsViewModel {
    /// Whether the icon is in the menu bar (Settings → General, `AppSettings.menuBarShowsSessions`).
    var isShown: Bool {
        didSet {
            guard isShown != oldValue else {
                return
            }
            store.set(isShown, for: AppSettings.menuBarShowsSessions)
            if isShown {
                startDetection()
            }
        }
    }

    /// The time the rows' durations are measured to.
    private(set) var now: ContinuousClock.Instant
    /// The wall-clock date read with `now`: the AI tool's file dates convert through it (`MenuBarMoment`).
    private(set) var wallNow: Date

    @ObservationIgnored private let source: any MenuBarSessionSource
    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let clock: @MainActor () -> ContinuousClock.Instant
    @ObservationIgnored private let wallClock: @MainActor () -> Date
    @ObservationIgnored private let frontProject: @MainActor () -> URL?
    @ObservationIgnored private let openTarget: @MainActor (TerminalNotificationTarget) -> Void
    @ObservationIgnored private let openApp: @MainActor () -> Void
    @ObservationIgnored private let startDetection: @MainActor () -> Void

    /// - Parameters:
    ///   - frontProject: the active project of the front project window (`ProjectWindowsModel.frontProject`).
    ///   - openTarget: brings Kite forward on a project and tab (`TerminalNotificationRouter.open`).
    ///   - openApp: brings Kite and its current window forward (Open Kite).
    ///   - startDetection: starts the rail poller (`ProjectRailViewModel.startPolling()`, idempotent).
    init(
        source: any MenuBarSessionSource,
        store: any SettingsStore,
        clock: @escaping @MainActor () -> ContinuousClock.Instant = { ContinuousClock.now },
        wallClock: @escaping @MainActor () -> Date = { Date() },
        frontProject: @escaping @MainActor () -> URL?,
        openTarget: @escaping @MainActor (TerminalNotificationTarget) -> Void,
        openApp: @escaping @MainActor () -> Void,
        startDetection: @escaping @MainActor () -> Void
    ) {
        self.source = source
        self.store = store
        self.clock = clock
        self.wallClock = wallClock
        self.frontProject = frontProject
        self.openTarget = openTarget
        self.openApp = openApp
        self.startDetection = startDetection
        now = clock()
        wallNow = wallClock()
        isShown = store.value(for: AppSettings.menuBarShowsSessions)
        if isShown {
            startDetection()
        }
    }

    var snapshot: MenuBarSessionsSnapshot {
        MenuBarSessionsSnapshot(projects: source.menuBarProjects, moment: moment)
    }

    /// `now` and `wallNow` together.
    var moment: MenuBarMoment {
        MenuBarMoment(instant: now, date: wallNow)
    }

    var iconState: MenuBarIconState {
        snapshot.iconState
    }

    /// Whether New AI Session is enabled: a project window is in front and its active project can start one. Read
    /// when the popover draws (the front window is not observable).
    var canStartNewSession: Bool {
        frontProject().map { source.canStartAISession(in: $0) } ?? false
    }

    /// Moves `now` to the clock's time and makes sure detection runs (the popover opened, or its minute tick).
    func refresh() {
        now = clock()
        wallNow = wallClock()
        if isShown {
            startDetection()
        }
    }

    /// A click on `row`: Kite comes forward with its project and tab.
    func open(_ row: MenuBarSessionRow) {
        openTarget(row.target)
    }

    /// New AI Session: starts one in the front project, then brings Kite forward to show it. Does nothing when
    /// `canStartNewSession` is `false`.
    func newAISession() {
        guard let project = frontProject(), source.canStartAISession(in: project) else {
            return
        }
        source.startAISession(in: project)
        openApp()
    }

    /// Open Kite.
    func openKite() {
        openApp()
    }
}
