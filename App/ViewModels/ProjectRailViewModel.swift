import CoreKit
import Foundation
import Observation
import os

/// The project rail of every project window: one instance app-wide (built in `AppEnvironment`), so one poll serves
/// all windows; each window passes its own project as the `current` URL.
///
/// The tiles follow the source's order and git state through observation; the terminal and Claude badges come from
/// `ProjectRailActivityPoller`. Actions go to injected services: window switching, Finder, the clipboard and the Open
/// Folder / recents flow.
///
/// It also owns the app-wide rail settings (read at init, written on change through the injected `SettingsStore`):
/// expanded or collapsed (`ProjectRailViewModel+Arrangement`) and the per-project avatar colours.
@MainActor
@Observable
final class ProjectRailViewModel {
    /// The latest terminal activity of each open project (from the poller).
    private(set) var terminalActivities: [URL: ProjectRailTerminalActivity] = [:]
    /// Whether the rail is expanded (names and status) in every project window.
    private(set) var isExpanded: Bool
    /// The avatar colours picked in the Color ▸ menu.
    private(set) var colorOverrides: ProjectRailColorOverrides
    /// The project whose tile is being dragged (any window's rail), until it is dropped or the drag ends.
    @ObservationIgnored var draggedProject: URL?

    @ObservationIgnored let source: any ProjectRailSource
    @ObservationIgnored private let switcher: any ProjectWindowSwitching
    @ObservationIgnored private let revealer: any FileRevealing
    @ObservationIgnored private let pasteboard: any PasteboardWriting
    @ObservationIgnored private let opener: any ProjectOpening
    @ObservationIgnored private let settings: any SettingsStore
    @ObservationIgnored let announcer: any ProjectRailAnnouncing
    @ObservationIgnored let logger: Logger
    @ObservationIgnored private(set) var poller: ProjectRailActivityPoller?

    init(
        source: any ProjectRailSource,
        switcher: any ProjectWindowSwitching,
        revealer: any FileRevealing,
        pasteboard: any PasteboardWriting,
        opener: any ProjectOpening,
        settings: any SettingsStore,
        announcer: any ProjectRailAnnouncing,
        logger: Logger,
        pollInterval: Duration = Timing.projectRailActivityPollInterval,
        sleep: @escaping ProjectRailActivityPoller.Sleep = { try await Task.sleep(for: $0) }
    ) {
        self.source = source
        self.switcher = switcher
        self.revealer = revealer
        self.pasteboard = pasteboard
        self.opener = opener
        self.settings = settings
        self.announcer = announcer
        self.logger = logger
        isExpanded = settings.value(for: AppSettings.projectRailIsExpanded)
        colorOverrides = settings.value(for: AppSettings.projectRailAvatarColors)
        poller = ProjectRailActivityPoller(source: source, interval: pollInterval, sleep: sleep) { [weak self] in
            self?.updateTerminalActivities($0)
        }
    }

    /// The tiles, in rail order.
    var items: [ProjectRailItem] {
        source.openProjectURLs.compactMap { url in
            source.railSnapshot(for: url).map { snapshot in
                let activity = terminalActivities[url] ?? .idle
                return ProjectRailItem(
                    url: url, snapshot: snapshot, terminal: activity.status,
                    foregroundProcess: activity.foregroundProcess, avatarOverride: colorOverrides.color(for: url)
                )
            }
        }
    }

    // MARK: Settings

    /// Expands or collapses the rail of every project window and remembers it.
    func setExpanded(_ expanded: Bool) {
        guard expanded != isExpanded else {
            return
        }
        isExpanded = expanded
        settings.set(expanded, for: AppSettings.projectRailIsExpanded)
    }

    /// The project's avatar colour override (`nil`: Automatic, the hash colour).
    func avatarOverride(for url: URL) -> ProjectAvatarColor? {
        colorOverrides.color(for: url)
    }

    /// Picks the project's avatar colour in every window and remembers it; `nil` (Automatic) removes the override.
    func setAvatarColor(_ color: ProjectAvatarColor?, for url: URL) {
        var overrides = colorOverrides
        overrides.setColor(color, for: url)
        guard overrides != colorOverrides else {
            return
        }
        colorOverrides = overrides
        settings.set(overrides, for: AppSettings.projectRailAvatarColors)
    }

    // MARK: Polling

    /// Starts the terminal poll (a rail appeared); does nothing while it runs or when no project is open.
    func startPolling() {
        poller?.start()
    }

    /// The open projects changed (a window closed): stops the poll when none is left.
    func projectsDidChange() {
        if source.openProjectURLs.isEmpty {
            poller?.stop()
            updateTerminalActivities([:])
        }
    }

    /// Assigns only a changed value (UX1-16): an equal assignment would still invalidate every window's rail (and a
    /// shown hint panel) on each poll round.
    private func updateTerminalActivities(_ activities: [URL: ProjectRailTerminalActivity]) {
        if activities != terminalActivities {
            terminalActivities = activities
        }
    }

    var isPolling: Bool {
        poller?.isRunning ?? false
    }

    // MARK: Switching

    /// Brings the window of `url` forward at the frame of `current`'s window. The current project does nothing.
    func switchTo(_ url: URL, from current: URL) {
        guard url != current, source.openProjectURLs.contains(url) else {
            return
        }
        logger.info("Project rail: switching project window")
        switcher.bringForward(url, matchingFrameOf: current)
    }

    /// ⌥⌘N: 1…8 by position, 9 the last project; no such project does nothing.
    func goToProject(atShortcutIndex slot: Int, from current: URL) {
        guard let url = projectURL(forShortcutIndex: slot) else {
            return
        }
        switchTo(url, from: current)
    }

    /// ⌘` / ⇧⌘` (Window > Next / Previous Project): one project along the rail from `current`, wrapping around;
    /// `false` (nothing happens) with fewer than two open projects.
    @discardableResult
    func goToAdjacentProject(_ direction: ProjectCycleDirection, from current: URL) -> Bool {
        guard let url = adjacentProjectURL(direction, from: current) else {
            return false
        }
        switchTo(url, from: current)
        return true
    }

    /// The project ⌘` / ⇧⌘` goes to from `current`, if any.
    func adjacentProjectURL(_ direction: ProjectCycleDirection, from current: URL) -> URL? {
        direction.neighbor(of: current, in: source.openProjectURLs)
    }

    /// The project ⌥⌘`slot` goes to, if any.
    func projectURL(forShortcutIndex slot: Int) -> URL? {
        let urls = source.openProjectURLs
        return ProjectShortcutSlot.index(forSlot: slot, count: urls.count).map { urls[$0] }
    }

    /// The ⌥⌘ slot that reaches `url` (shown in its popover), if any.
    func shortcutIndex(of url: URL) -> Int? {
        let urls = source.openProjectURLs
        return urls.firstIndex(of: url).flatMap { ProjectShortcutSlot.slot(forIndex: $0, count: urls.count) }
    }

    // MARK: Context menu

    func revealInFinder(_ url: URL) {
        revealer.reveal(url)
    }

    func copyPath(_ url: URL) {
        pasteboard.write(ProjectRelativePath.absoluteText(of: url))
    }

    /// Asks the project's window to close: its close guard asks about running jobs and unsaved changes first.
    func closeProject(_ url: URL) {
        switcher.requestClose(url)
    }

    // MARK: Footer

    /// The recent projects that are not open, most recent first (the clock menu).
    var recentProjects: [RecentProjectItem] {
        let open = Set(source.openProjectURLs.map(ProjectAvatarColor.pathKey(of:)))
        return opener.recentItems.filter { !open.contains(ProjectAvatarColor.pathKey(of: $0.url)) }
    }

    var canClearRecents: Bool {
        opener.hasRecentProjects
    }

    func clearRecents() {
        opener.clearRecents()
    }

    /// "+": the system folder picker (as ⌘O); the chosen project goes where "Open projects in" says (the current
    /// window by default, or a new window); one already open becomes active in its window, which comes forward.
    func openFolder(reportingTo errors: WorkspaceErrorReporter?, presenter: some ProjectPresenting) async {
        guard let project = await opener.openFolderFromPicker(reportingTo: errors) else {
            return // Cancelled, or the error is already shown.
        }
        presenter.present(project)
    }

    /// A recent project from the clock menu.
    func openRecent(
        _ item: RecentProjectItem,
        reportingTo errors: WorkspaceErrorReporter?,
        presenter: some ProjectPresenting
    ) async {
        guard let project = await opener.openRecent(item, reportingTo: errors) else {
            return
        }
        presenter.present(project)
    }
}
