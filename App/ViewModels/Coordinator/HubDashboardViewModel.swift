import CoreKit
import Foundation
import Observation
import os

/// The Coordinator dashboard (HUBV2, option A): the side panel beside the hub window's terminal. One instance
/// app-wide, owned by the composition root; only the hub's window shows it (`isHub`).
///
/// **Data:** the hub's `projects.md` and `ledger.md` and each project's `docs/slp/STATUS.md`, read off the main actor
/// (`HubDashboardFileReading`) when a panel appears and again on every change the file watcher reports while one is
/// visible (`+Watching`); merged with the sessions board's live tabs at every render (`snapshot`), so a tab's state
/// follows the board. Nothing is read or watched while no panel is visible. Read only: no file is ever written.
///
/// **Visibility** is remembered per hub (`AppSettings.coordinatorDashboardHiddenHubs`), the width once
/// (`AppSettings.coordinatorDashboardWidth`).
@MainActor
@Observable
final class HubDashboardViewModel {
    struct Dependencies {
        var store: any SettingsStore
        var reader: any HubDashboardFileReading
        var watcher: any FileWatcher
        /// The board's live tabs now (observed: the registry's tabs).
        var live: @MainActor () -> HubLiveSessions
        /// The board's wall clock (observed: it moves on the board's tick while a board or this panel is visible).
        var now: @MainActor () -> Date
        /// The panel counts as a visible board: the clock ticks and the agent tabs' facts are wanted.
        var boardAppeared: @MainActor () -> Void
        var boardDisappeared: @MainActor () -> Void
        var actions: HubDashboardActions
        var calendar: Calendar = .current
        var logger: Logger
    }

    /// The last read; `nil` before the first one finished.
    var sources: HubDashboardSources?
    var isReading = false
    /// A folder could not be watched: the footer says changes are not followed until Refresh.
    var watchFailed = false
    private(set) var hubFolderPath: String
    private(set) var hiddenHubs: [URL]
    /// The panel's width (a drag moves it live; `commitWidth()` stores it).
    private(set) var preferredWidth: CGFloat
    /// The row whose actions show (clicked last).
    var selectedRowID: String?

    @ObservationIgnored let dependencies: Dependencies
    @ObservationIgnored var visiblePanels = 0
    @ObservationIgnored var watchTasks: [URL: Task<Void, Never>] = [:]
    @ObservationIgnored var readTask: Task<Void, Never>?
    @ObservationIgnored var readAgain = false

    init(_ dependencies: Dependencies) {
        self.dependencies = dependencies
        hubFolderPath = dependencies.store.value(for: AppSettings.aiCoordinatorFolder)
        hiddenHubs = dependencies.store.value(for: AppSettings.coordinatorDashboardHiddenHubs)
        preferredWidth = HubDashboardPlacement
            .clamped(dependencies.store.value(for: AppSettings.coordinatorDashboardWidth))
    }

    // MARK: Hub

    /// The stored hub folder; `nil` when none is chosen.
    var hub: URL? {
        hubFolderPath.isEmpty ? nil : URL(filePath: hubFolderPath, directoryHint: .isDirectory).standardizedFileURL
    }

    /// Whether `project` is the hub folder (its window shows the panel).
    func isHub(_ project: URL) -> Bool {
        guard let hub else {
            return false
        }
        return Self.comparablePath(project) == Self.comparablePath(hub)
    }

    /// Reads the stored hub folder again (Settings or Window → Coordinator stored one); a new hub is read afresh.
    func refreshHubFolder() {
        let path = dependencies.store.value(for: AppSettings.aiCoordinatorFolder)
        guard path != hubFolderPath else {
            return
        }
        hubFolderPath = path
        sources = nil
        if visiblePanels > 0 {
            read()
        }
    }

    // MARK: Snapshot

    /// The rows now: the last read merged with the live tabs; `nil` before the first read.
    var snapshot: HubDashboardSnapshot? {
        sources.map { HubDashboardSnapshot(sources: $0, live: dependencies.live(), calendar: dependencies.calendar) }
    }

    var now: Date {
        dependencies.now()
    }

    // MARK: Visibility and width

    func isShown(in hub: URL) -> Bool {
        !hiddenHubs.contains(hub.standardizedFileURL)
    }

    /// Window → Coordinator Dashboard and the header's Hide button: shows or hides the panel in `hub`'s window.
    func toggle(in hub: URL) {
        let url = hub.standardizedFileURL
        if hiddenHubs.contains(url) {
            hiddenHubs.removeAll { $0 == url }
        } else {
            hiddenHubs.append(url)
        }
        dependencies.store.set(hiddenHubs, for: AppSettings.coordinatorDashboardHiddenHubs)
    }

    /// Window → Coordinator Dashboard (⌃⌥⌘D) from `project`'s window (audit 0.1.10 D4): in the hub's window it shows
    /// or hides the panel; anywhere else the panel is shown in the hub's window, and the caller goes to the
    /// Coordinator (`.openCoordinator`: its window comes forward, or the introduction asks for a hub folder).
    func dashboardKey(from project: URL) -> HubDashboardKeyOutcome {
        if isHub(project) {
            toggle(in: project)
            return .toggled
        }
        if let hub {
            hiddenHubs.removeAll { Self.comparablePath($0) == Self.comparablePath(hub) }
            dependencies.store.set(hiddenHubs, for: AppSettings.coordinatorDashboardHiddenHubs)
        }
        return .openCoordinator
    }

    /// A drag of the panel's edge: the width follows at once, clamped.
    func resize(to width: CGFloat) {
        preferredWidth = HubDashboardPlacement.clamped(width)
    }

    /// The drag ended: the width is stored.
    func commitWidth() {
        dependencies.store.set(Double(preferredWidth), for: AppSettings.coordinatorDashboardWidth)
    }

    // MARK: Actions

    /// Runs `action` for `row`. Answer in Coordinator: `answer(_:bundle:locale:)`.
    func perform(_ action: HubDashboardAction, on row: HubSupervisorRow, bundle: Bundle, locale: Locale) async {
        selectedRowID = row.id
        let actions = dependencies.actions
        switch action {
        case .answer:
            await answer(row, bundle: bundle, locale: locale)
        case .jump:
            if let session = row.session {
                actions.jump(session)
            }
        case .start:
            if let launch = row.launch {
                await actions.startSupervisor(launch)
            }
        case .open:
            if let folder = row.folder {
                await actions.openProject(folder)
            }
        case .send:
            if let session = row.session {
                await actions.send(session)
            }
        }
    }

    /// Types a draft about `row`'s first decision in `locale`'s language (the view's) at the hub's Coordinator prompt,
    /// never Return. When Claude Code does not run there, the Coordinator is started first (Window → Coordinator's
    /// path) and the draft is typed once its prompt is ready; if it is not ready in time the hub window's banner says
    /// so.
    private func answer(_ row: HubSupervisorRow, bundle: Bundle, locale: Locale) async {
        guard let hub, let decision = row.decisions.first else {
            return
        }
        let actions = dependencies.actions
        let draft = HubDashboardText.answerDraft(project: row.name, decision: decision, bundle: bundle, locale: locale)
        if await actions.typeInCoordinator(hub, draft) {
            return
        }
        await actions.startCoordinator(hub)
        if await !actions.typeWhenCoordinatorReady(hub, draft) {
            actions.report(hub, HubDashboardError.coordinatorNotRunning)
        }
    }

    private static func comparablePath(_ url: URL) -> String {
        let path = url.standardizedFileURL.path(percentEncoded: false)
        return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
    }
}
