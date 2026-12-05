import CoreKit
import Foundation
import Observation
import os

/// Opening projects, app-wide (shared by every window): Open Folder…, recent projects, the projects to restore on
/// launch and the Welcome window's open errors. It validates folders and records recents; the windows themselves are
/// opened by the view layer (`ProjectWindowPresenter`) and get their workspaces from `WorkspaceRegistry`.
@MainActor
@Observable
final class ProjectPickerViewModel {
    private(set) var recentItems: [RecentProjectItem] = []
    /// The last open failure shown in the Welcome window's banner until dismissed.
    private(set) var error: ProjectOpenError?
    /// App-wide settings errors, shown in the Welcome banner when there is no open failure.
    @ObservationIgnored let settingsErrors: SettingsErrorCenter
    /// The recents rows' branch lines (round 3); `nil` shows none (tests that do not read git).
    @ObservationIgnored let recentBranches: RecentBranchesViewModel?

    @ObservationIgnored private var recents: RecentProjectsList
    @ObservationIgnored private var didRestore = false
    /// The open projects stored by the previous run, read at launch before any window can rewrite them (the system
    /// may restore a project window, which registers itself, before the Welcome window asks what to restore).
    @ObservationIgnored private let launchOpenProjects: [URL]
    /// The project windows stored by the previous run, read at launch for the same reason (`nil`: never written).
    @ObservationIgnored private let launchWindows: [ProjectWindowRecord]?
    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let picker: any FolderPicking
    @ObservationIgnored private let validator: any FolderValidating
    @ObservationIgnored private let appName: String
    @ObservationIgnored private let version: AppVersion?
    @ObservationIgnored private let logger: Logger
    /// `false` when running under tests: launch never reopens projects.
    @ObservationIgnored private let restoresOpenProjects: Bool

    init(
        store: any SettingsStore,
        picker: any FolderPicking,
        validator: any FolderValidating,
        appName: String,
        logger: Logger,
        restoresOpenProjects: Bool = true,
        settingsErrors: SettingsErrorCenter = SettingsErrorCenter(),
        version: AppVersion? = nil,
        recentBranches: RecentBranchesViewModel? = nil
    ) {
        self.version = version
        self.recentBranches = recentBranches
        self.settingsErrors = settingsErrors
        self.store = store
        self.picker = picker
        self.validator = validator
        self.appName = appName
        self.logger = logger
        self.restoresOpenProjects = restoresOpenProjects
        launchOpenProjects = store.value(for: AppSettings.openProjects)
        launchWindows = store.value(for: AppSettings.projectWindows)
        recents = RecentProjectsList(urls: store.value(for: AppSettings.recentProjects))
        recentItems = recents.urls.map { item($0, isAvailable: true) }
    }

    /// The Welcome window's title: the app name.
    var windowTitle: String {
        appName
    }

    /// The Welcome brand column's version line ("Version 0.1.0 (Build 1)"), or `nil` without a bundle version. The view
    /// passes its `\.locale` and that language's `.lproj`, so the line follows the same language as its `Text`s.
    func versionText(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        version?.displayText(bundle: bundle, locale: locale)
    }

    /// The open failure in the process's language (tests); the banner reads `bannerMessage(locale:)`.
    var errorMessage: String? {
        // process-language: tests only
        error?.errorDescription
    }

    /// The Welcome window's banner: the last open failure, otherwise the latest settings error.
    var bannerMessage: String? {
        errorMessage ?? settingsErrors.message
    }

    /// `bannerMessage` in `locale`'s language (the Welcome window's `\.locale`).
    func bannerMessage(locale: Locale) -> String? {
        error?.message(locale: locale) ?? settingsErrors.message(locale: locale)
    }

    /// Dismisses the message `bannerMessage` currently shows.
    func dismissBanner() {
        if error != nil {
            dismissError()
        } else {
            settingsErrors.dismiss()
        }
    }

    var hasRecentProjects: Bool {
        !recentItems.isEmpty
    }

    /// The recent project URLs; changes whenever the list changes (used to re-check availability).
    var recentURLs: [URL] {
        recents.urls
    }

    /// File > Open Folder…: asks for a folder and validates it (see `open(_:reportingTo:)`). Cancelling changes
    /// nothing and returns `nil`.
    func openFolderFromPicker(reportingTo errors: WorkspaceErrorReporter?) async -> Project? {
        guard let url = await picker.pickFolder() else {
            return nil
        }
        return await open(url, reportingTo: errors)
    }

    /// Validates `url` and records it in the recent projects; returns the project with its canonical URL. On
    /// failure the error goes to `errors` (the project window the command came from) when given, otherwise to the
    /// Welcome banner, and `nil` is returned.
    func open(_ url: URL, reportingTo errors: WorkspaceErrorReporter?) async -> Project? {
        do {
            let project = try await Project(url: validator.validateDirectory(url))
            didOpen(project)
            return project
        } catch {
            logger.error("Could not open folder \(url.path(percentEncoded: false), privacy: .private)")
            if let errors {
                errors.report(error)
            } else {
                self.error = error
            }
            return nil
        }
    }

    /// A recent project: opened like any folder; when that fails (the error is shown) the rows are checked again, so
    /// a folder that is gone shows as missing at once in Welcome and in File > Open Recent (AUDIT3 WL3).
    func openRecent(_ item: RecentProjectItem, reportingTo errors: WorkspaceErrorReporter?) async -> Project? {
        let project = await open(item.url, reportingTo: errors)
        if project == nil {
            await refreshAvailability()
        }
        return project
    }

    /// The project a project window shows: validates the window's URL (it may come from the system's window
    /// restoration after the folder was deleted) without touching the recents. On failure the error is shown in the
    /// Welcome banner and `nil` is returned.
    func project(forWindow url: URL?) async -> Project? {
        guard let url else {
            logger.error("A project window was opened without a folder")
            return nil
        }
        do {
            return try await Project(url: validator.validateDirectory(url))
        } catch {
            logger.error("Project window folder is unavailable \(url.path(percentEncoded: false), privacy: .private)")
            report(error)
            return nil
        }
    }

    /// Shows `error` in the Welcome banner.
    func report(_ error: ProjectOpenError) {
        self.error = error
    }

    /// The project windows to reopen on launch: the stored windows (`AppSettings.projectWindows`; never written yet:
    /// the stored open projects, or once the legacy last opened project, as one window) with the folders that still
    /// exist, in stored order, as canonical URLs, each folder once over all windows (the same folder stored in two
    /// forms, e.g. through a symlink, is restored once). A window left without folders is dropped. Missing folders are
    /// skipped silently and the stored windows (and `openProjects`) are rewritten without them. Returns `[]` when
    /// restoring is disabled (under tests) and on every later call.
    func windowsToRestore() async -> [ProjectWindowRecord] {
        guard !didRestore else {
            return []
        }
        didRestore = true
        guard restoresOpenProjects else {
            return []
        }
        let stored = storedWindows()
        var seen: Set<URL> = []
        var restored: [ProjectWindowRecord] = []
        for record in stored {
            var projects: [URL] = []
            var active: URL?
            for url in record.projects {
                guard let canonical = await existingCanonical(url), !seen.contains(canonical) else {
                    continue
                }
                seen.insert(canonical)
                projects.append(canonical)
                active = url == record.active ? canonical : active
            }
            if !projects.isEmpty {
                restored.append(ProjectWindowRecord(
                    id: record.id, projects: projects, active: active, isFullScreen: record.isFullScreen,
                    frame: record.frame
                ))
            }
        }
        if restored != stored {
            store.set(restored, for: AppSettings.projectWindows)
            store.set(restored.flatMap(\.projects), for: AppSettings.openProjects)
        }
        return restored
    }

    /// The canonical form of `url` when it is still a folder, else `nil` (logged, never shown).
    private func existingCanonical(_ url: URL) async -> URL? {
        do {
            return try await validator.validateDirectory(url)
        } catch {
            logger.info("A project to restore is no longer available; skipping it")
            return nil
        }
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

    /// Re-checks which recent folders still exist, all at once: each result is applied to its row as it lands, so one
    /// slow path (an unmounted drive) never delays the other rows. The list keeps its order.
    func refreshAvailability() async {
        let urls = recents.urls
        await withTaskGroup(of: (URL, Bool).self) { group in
            for url in urls {
                group.addTask { [validator] in
                    await (url, validator.isExistingDirectory(url))
                }
            }
            for await (url, isAvailable) in group {
                guard recents.urls == urls else {
                    continue // The list changed while checking; the newer change triggers its own refresh.
                }
                applyAvailability(isAvailable, to: url)
            }
        }
    }

    /// One folder check's result, in place.
    private func applyAvailability(_ isAvailable: Bool, to url: URL) {
        guard let index = recentItems.firstIndex(where: { $0.url == url }) else {
            return
        }
        let updated = item(url, isAvailable: isAvailable)
        if recentItems[index] != updated {
            recentItems[index] = updated
        }
    }

    private func didOpen(_ project: Project) {
        logger.info("Opening project \(project.url.path(percentEncoded: false), privacy: .private)")
        error = nil
        updateRecents(recents.inserting(project.url), opened: project.url)
    }

    /// The windows stored by the previous run. Never written yet: the stored open projects as one window; when there
    /// are none, the legacy last opened project, migrated once (moved into `openProjects` and cleared, so it is never
    /// restored again after the user closes every window).
    private func storedWindows() -> [ProjectWindowRecord] {
        if let launchWindows {
            return launchWindows
        }
        var open = launchOpenProjects
        let legacy = store.value(for: AppSettings.lastOpenedProject)
        if open.isEmpty, let legacy {
            store.set(nil, for: AppSettings.lastOpenedProject)
            store.set([legacy], for: AppSettings.openProjects)
            open = [legacy]
        }
        return ProjectWindowRecord.migrated(openProjects: open, lastOpened: legacy).map { [$0] } ?? []
    }

    private func updateRecents(_ newRecents: RecentProjectsList, opened: URL? = nil) {
        recents = newRecents
        store.set(newRecents.urls, for: AppSettings.recentProjects)
        let known = Dictionary(recentItems.map { ($0.url, $0.isAvailable) }, uniquingKeysWith: { first, _ in first })
        recentItems = newRecents.urls.map { url in
            item(url, isAvailable: url == opened || (known[url] ?? true))
        }
    }

    /// A recent project row with the project's rail avatar (the stored colour override, else the path's colour).
    private func item(_ url: URL, isAvailable: Bool) -> RecentProjectItem {
        let overrides = store.value(for: AppSettings.projectRailAvatarColors)
        return RecentProjectItem(url: url, isAvailable: isAvailable, avatar: overrides.color(for: url))
    }
}
