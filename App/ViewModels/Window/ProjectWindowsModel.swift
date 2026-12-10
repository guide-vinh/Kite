import CoreKit
import Foundation
import Observation
import os

/// The project windows and their projects, app-wide (one instance, `AppEnvironment`): each window holds an ordered list
/// of projects and one active project, which it shows. A project is in at most one window. `WorkspaceRegistry` stays
/// the owner of each project's workspace; this model only says which window shows which project.
///
/// A window has a record from the moment it is planned (a project opened into a new window, or a window to restore at
/// launch) and a view once its `ProjectWindowView` claims the id (`claim(_:token:)`): only windows with a view count as
/// the "current window" that opened projects join. Every change is persisted (`AppSettings.projectWindows`) until the
/// app quits (`prepareForTermination()`), so relaunch restores each window with its projects and its active one.
@MainActor
@Observable
final class ProjectWindowsModel {
    /// Every window, in the order they were planned.
    private(set) var records: [ProjectWindowRecord] = []

    /// The view token of each window that has a view.
    @ObservationIgnored private var views: [ProjectWindowID: UUID] = [:]
    /// The windows with a view, most recently key first.
    @ObservationIgnored private var keyOrder: [ProjectWindowID] = []
    @ObservationIgnored private(set) var isTerminating = false
    /// `nil`: nothing is persisted (a window rendered on its own in tests).
    @ObservationIgnored private let store: (any SettingsStore)?
    @ObservationIgnored let logger: Logger
    @ObservationIgnored var restoreTask: Task<Void, Never>?
    /// The launch restore is done (`restoreIfNeeded()`).
    @ObservationIgnored var hasRestored = false
    /// The project window closed last in this run, as it was (FR-PRJ-13); `nil` when it was left without projects.
    @ObservationIgnored private(set) var lastClosed: ProjectWindowRecord?
    /// The ids of the windows the launch restore added (`addRestored(_:)`).
    @ObservationIgnored private var restoredIDs: Set<ProjectWindowID> = []
    /// The windows of the previous run, validated (`ProjectPickerViewModel.windowsToRestore()`).
    @ObservationIgnored let loadRestorable: @MainActor () async -> [ProjectWindowRecord]

    init(
        store: (any SettingsStore)?,
        logger: Logger,
        loadRestorable: @escaping @MainActor () async -> [ProjectWindowRecord] = { [] }
    ) {
        self.store = store
        self.logger = logger
        self.loadRestorable = loadRestorable
    }

    // MARK: Reading

    func record(for id: ProjectWindowID) -> ProjectWindowRecord? {
        records.first { $0.id == id }
    }

    func projects(in id: ProjectWindowID) -> [URL] {
        record(for: id)?.projects ?? []
    }

    func activeProject(in id: ProjectWindowID) -> URL? {
        record(for: id)?.active
    }

    /// The window that holds `url`, if any.
    func window(containing url: URL) -> ProjectWindowID? {
        records.first { $0.projects.contains(url) }?.id
    }

    func hasView(_ id: ProjectWindowID) -> Bool {
        views[id] != nil
    }

    /// The window opened projects join: the project window that was key last, while it has a view.
    var currentWindow: ProjectWindowID? {
        keyOrder.first
    }

    /// The windows with a view, most recently key first.
    var windowsByLastUse: [ProjectWindowID] {
        keyOrder
    }

    /// At a cold launch, after the restore and before any window has a view: the first restored window still
    /// waiting for its view (a folder from the Dock or `open -a` joins it, as it would join the current window).
    var restoredWindowAwaitingView: ProjectWindowID? {
        guard keyOrder.isEmpty else {
            return nil
        }
        return records.first { restoredIDs.contains($0.id) && !hasView($0.id) }?.id
    }

    // MARK: Windows

    /// The view `token` shows window `id`: `true` when no other view does (a repeated claim by the same view is fine).
    /// A second view for the same id, or a view for an id without a record, must close.
    func claim(_ id: ProjectWindowID, token: UUID) -> Bool {
        guard record(for: id) != nil else {
            logger.info("A project window has no record; closing it")
            return false
        }
        if let owner = views[id], owner != token {
            logger.info("Project window already shown; closing the duplicate")
            return false
        }
        if views[id] == nil {
            views[id] = token
            keyOrder.append(id)
        }
        return true
    }

    /// Window `id` became key: it is the current window from now on.
    func windowBecameKey(_ id: ProjectWindowID) {
        guard views[id] != nil else {
            return
        }
        keyOrder.removeAll { $0 == id }
        keyOrder.insert(id, at: 0)
    }

    /// Plans a new window holding `url` (taken out of any other window) and returns its id.
    func makeWindow(with url: URL) -> ProjectWindowID {
        detach(url)
        let record = ProjectWindowRecord(projects: [url])
        records.append(record)
        persist()
        return record.id
    }

    /// Adds the restored windows that are not known yet (by id, and without projects another window already holds).
    func addRestored(_ restored: [ProjectWindowRecord]) {
        for record in restored where self.record(for: record.id) == nil {
            let free = record.projects.filter { window(containing: $0) == nil }
            if !free.isEmpty {
                records.append(ProjectWindowRecord(
                    id: record.id, projects: free, active: record.active, isFullScreen: record.isFullScreen,
                    frame: record.frame
                ))
                restoredIDs.insert(record.id)
            }
        }
        persist()
    }

    /// The window `id` (its view `token`) closed: forgets it and returns the projects it held. A token that does not
    /// own the window (a duplicate view) changes nothing and returns `[]`.
    @discardableResult
    func windowClosed(_ id: ProjectWindowID, token: UUID) -> [URL] {
        guard views[id] == token else {
            return []
        }
        views[id] = nil
        keyOrder.removeAll { $0 == id }
        let projects = projects(in: id)
        lastClosed = projects.isEmpty ? nil : record(for: id)
        records.removeAll { $0.id == id }
        persist()
        return projects
    }

    /// Hands out `lastClosed` and forgets it.
    func takeLastClosed() -> ProjectWindowRecord? {
        defer { lastClosed = nil }
        return lastClosed
    }

    // MARK: Projects

    /// Adds `url` to window `id` (at the end; taken out of any other window) and makes it the active project there.
    func add(_ url: URL, to id: ProjectWindowID) {
        guard index(of: id) != nil else {
            return
        }
        if window(containing: url) != id {
            detach(url) // May drop another, emptied record: look the index up again after it.
            if let index = index(of: id) {
                records[index].projects.append(url)
            }
        }
        activate(url, in: id)
    }

    /// Makes `url`, one of window `id`'s projects, its active project.
    func activate(_ url: URL, in id: ProjectWindowID) {
        guard let index = index(of: id), records[index].projects.contains(url), records[index].active != url else {
            return
        }
        records[index].active = url
        persist()
    }

    /// Window `id` entered (`true`) or left macOS full screen: remembered for the next launch (MAXRESTORE). Not
    /// written while the app quits (`persist()`), so a window that leaves full screen as it closes keeps the flag.
    func setFullScreen(_ isFullScreen: Bool, in id: ProjectWindowID) {
        guard let index = index(of: id), records[index].isFullScreen != isFullScreen else {
            return
        }
        records[index].isFullScreen = isFullScreen
        persist()
    }

    /// Window `id` was moved or resized outside full screen: its frame is remembered for the next launch (STATEFIX).
    /// Not written while the app quits (`persist()`), so the frames of windows closing then are kept.
    func setFrame(_ frame: WindowFrame, in id: ProjectWindowID) {
        guard let index = index(of: id), records[index].frame != frame else {
            return
        }
        records[index].frame = frame
        persist()
    }

    /// Takes `url` out of its window; the window's next project (else the previous one) becomes active when `url` was.
    /// A window left without projects is forgotten. Returns the window `url` was in.
    @discardableResult
    func removeProject(_ url: URL) -> ProjectWindowID? {
        guard let id = window(containing: url) else {
            return nil
        }
        detach(url)
        persist()
        return id
    }

    /// Orders every window's projects as `railOrder` (the app-wide rail order); projects not in it keep their place
    /// after the others.
    func reorder(by railOrder: [URL]) {
        var changed = false
        for index in records.indices {
            let sorted = records[index].projects.sorted { lhs, rhs in
                (railOrder.firstIndex(of: lhs) ?? .max) < (railOrder.firstIndex(of: rhs) ?? .max)
            }
            if sorted != records[index].projects {
                records[index].projects = sorted
                changed = true
            }
        }
        if changed {
            persist()
        }
    }

    /// The app is quitting: the windows' records stay as they are for the next launch, stored back to front (the window
    /// that was key last comes last), so the launch restore, which opens them in order, brings that window to the
    /// front again, as macOS does (BASICS3 W23). Calling it again does nothing.
    func prepareForTermination() {
        guard !isTerminating else {
            return
        }
        let rank = Dictionary(uniqueKeysWithValues: keyOrder.enumerated().map { ($1, $0) })
        let unranked = keyOrder.count
        records = records.enumerated()
            .sorted { lhs, rhs in
                let left = rank[lhs.element.id] ?? unranked, right = rank[rhs.element.id] ?? unranked
                return left != right ? left > right : lhs.offset < rhs.offset
            }
            .map(\.element)
        persist()
        isTerminating = true
    }

    // MARK: Private

    private func index(of id: ProjectWindowID) -> Int? {
        records.firstIndex { $0.id == id }
    }

    /// Takes `url` out of the window that holds it (no persist); drops records left empty only if they have no view.
    private func detach(_ url: URL) {
        guard let index = records.firstIndex(where: { $0.projects.contains(url) }),
              let position = records[index].projects.firstIndex(of: url)
        else {
            return
        }
        records[index].projects.remove(at: position)
        let remaining = records[index].projects
        if records[index].active == url {
            records[index].active = remaining.isEmpty ? nil : remaining[min(position, remaining.count - 1)]
        }
        if remaining.isEmpty, views[records[index].id] == nil {
            records.remove(at: index)
        }
    }

    func persist() {
        guard !isTerminating, let store else {
            return
        }
        store.set(records.filter { !$0.projects.isEmpty }, for: AppSettings.projectWindows)
    }
}
