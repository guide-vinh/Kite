import CoreKit
import Foundation
import Observation
import os

/// Opening projects: Open Folder…, recent projects, restoring the last project on launch, open errors.
@MainActor
@Observable
final class ProjectPickerViewModel {
    /// The workspace of the open project, or `nil` while the welcome screen is shown.
    private(set) var workspace: WorkspaceViewModel?
    private(set) var recentItems: [RecentProjectItem] = []
    /// The last open failure from a user action; shown in the error banner until dismissed.
    private(set) var error: ProjectOpenError?
    /// Real folder icons of the Welcome screen's recent projects (cached, looked up off the main actor).
    @ObservationIgnored let icons: FileIconStore

    @ObservationIgnored private var recents: RecentProjectsList
    @ObservationIgnored private var didRestore = false
    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let picker: any FolderPicking
    @ObservationIgnored private let validator: any FolderValidating
    @ObservationIgnored private let appName: String
    @ObservationIgnored private let logger: Logger
    /// `false` when running under tests: launch never reopens the last project.
    @ObservationIgnored private let restoresLastProject: Bool
    @ObservationIgnored private let makeWorkspace: @MainActor (Project) -> WorkspaceViewModel

    init(
        store: any SettingsStore,
        picker: any FolderPicking,
        validator: any FolderValidating,
        appName: String,
        logger: Logger,
        icons: FileIconStore,
        restoresLastProject: Bool = true,
        makeWorkspace: @escaping @MainActor (Project) -> WorkspaceViewModel
    ) {
        self.icons = icons
        self.store = store
        self.picker = picker
        self.validator = validator
        self.appName = appName
        self.logger = logger
        self.restoresLastProject = restoresLastProject
        self.makeWorkspace = makeWorkspace
        recents = RecentProjectsList(urls: store.value(for: AppSettings.recentProjects))
        recentItems = recents.urls.map { RecentProjectItem(url: $0, isAvailable: true) }
    }

    var currentProject: Project? {
        workspace?.project
    }

    /// Project name when a project is open, the app name otherwise.
    var windowTitle: String {
        currentProject?.name ?? appName
    }

    var welcomeTitle: String {
        String(localized: "welcome.title", defaultValue: "Welcome to \(appName)")
    }

    var errorMessage: String? {
        error?.errorDescription
    }

    /// The one error banner of the window: the last open failure first, otherwise the open workspace's error.
    var bannerMessage: String? {
        errorMessage ?? workspace?.errorMessage
    }

    /// Dismisses the message `bannerMessage` currently shows.
    func dismissBanner() {
        if error != nil {
            dismissError()
        } else {
            workspace?.dismissError()
        }
    }

    var hasRecentProjects: Bool {
        !recentItems.isEmpty
    }

    /// The recent project URLs; changes whenever the list changes (used to re-check availability).
    var recentURLs: [URL] {
        recents.urls
    }

    /// File > Open Folder…: asks for a folder and opens it. Cancelling changes nothing.
    func openFolderFromPicker() async {
        guard let url = await picker.pickFolder() else {
            return
        }
        await open(url)
    }

    /// Validates and opens `url`. On failure the error is shown and nothing else changes.
    func open(_ url: URL) async {
        do {
            let canonical = try await validator.validateDirectory(url)
            didOpen(Project(url: canonical))
        } catch {
            logger.error("Could not open folder \(url.path(percentEncoded: false), privacy: .private)")
            self.error = error
        }
    }

    func openRecent(_ item: RecentProjectItem) async {
        await open(item.url)
    }

    /// Reopens the last project on launch if it still exists. Fails silently (not a user action).
    /// When restoring is disabled (under tests) it only refreshes the recent projects' availability.
    func restoreLastProject() async {
        guard !didRestore, workspace == nil else {
            return
        }
        didRestore = true
        if restoresLastProject, let url = store.value(for: AppSettings.lastOpenedProject) {
            do {
                let canonical = try await validator.validateDirectory(url)
                didOpen(Project(url: canonical))
            } catch {
                logger.info("Last project is no longer available; showing the welcome screen")
            }
        }
        await refreshAvailability()
    }

    func removeRecent(_ url: URL) {
        updateRecents(recents.removing(url))
    }

    func clearRecents() {
        updateRecents(RecentProjectsList(urls: []))
    }

    func dismissError() {
        error = nil
    }

    /// Re-checks which recent folders still exist.
    func refreshAvailability() async {
        let urls = recents.urls
        var items: [RecentProjectItem] = []
        for url in urls {
            let isAvailable = await validator.isExistingDirectory(url)
            items.append(RecentProjectItem(url: url, isAvailable: isAvailable))
        }
        guard recents.urls == urls else {
            return // The list changed while checking; the newer change triggers its own refresh.
        }
        recentItems = items
    }

    private func didOpen(_ project: Project) {
        logger.info("Opened project \(project.url.path(percentEncoded: false), privacy: .private)")
        error = nil
        workspace?.close()
        workspace = makeWorkspace(project)
        store.set(project.url, for: AppSettings.lastOpenedProject)
        updateRecents(recents.inserting(project.url), opened: project.url)
    }

    private func updateRecents(_ newRecents: RecentProjectsList, opened: URL? = nil) {
        recents = newRecents
        store.set(newRecents.urls, for: AppSettings.recentProjects)
        let known = Dictionary(recentItems.map { ($0.url, $0.isAvailable) }, uniquingKeysWith: { first, _ in first })
        recentItems = newRecents.urls.map { url in
            RecentProjectItem(url: url, isAvailable: url == opened || (known[url] ?? true))
        }
    }
}
