import CoreKit
import Foundation
import Observation
import os

/// The workspaces of the open projects, one per canonical project URL. A project window holds one or more projects
/// (brief 42c, `ProjectWindowsModel`); the rail order is `openProjectURLs`.
///
/// A project window claims the workspace of each of its projects here (`claimWorkspace(for:window:)`): the first
/// window that claims a project owns it, and any other window resolving to the same canonical folder is told to drop it
/// (`WorkspaceClaim.shownElsewhere`), so a project is never in two windows, even when two paths open one (Kite's own
/// launch restore and the system's window restoration). Closing a window, or Close Project, calls `close(_:)` for
/// each project concerned, which ends only that workspace (its background work, its terminal sessions, its layout
/// save). The list of open projects is persisted (`AppSettings.openProjects`, in rail order) on every open, move and
/// close; quitting the app (`prepareForTermination()`) closes every workspace but keeps that list.
@MainActor
@Observable
final class WorkspaceRegistry {
    /// The canonical URLs of the open projects, in open order.
    private(set) var openProjectURLs: [URL] = []
    /// `true` once the app is quitting: closes no longer change the persisted list.
    private(set) var isTerminating = false

    @ObservationIgnored private var workspaces: [URL: WorkspaceViewModel] = [:]
    /// The window that shows each open project.
    @ObservationIgnored private var owners: [URL: UUID] = [:]
    @ObservationIgnored private let store: any SettingsStore
    @ObservationIgnored private let logger: Logger
    @ObservationIgnored private let makeWorkspace: @MainActor (Project) -> WorkspaceViewModel
    /// Called with the new rail order after a move (the project windows follow it, `ProjectWindowsModel.reorder`).
    @ObservationIgnored var onOrderChange: (@MainActor ([URL]) -> Void)?
    /// Called with a project's URL right after its workspace was made (the coordinator's pending tab,
    /// `CoordinatorLauncher.workspaceCreated`).
    @ObservationIgnored var onWorkspaceCreated: (@MainActor (URL) -> Void)?
    /// Where the probe round reads the agent tabs' facts (step 52, set by the menu bar's wiring); `nil`: none read.
    @ObservationIgnored var agentFacts: TerminalAgentFactsFeed?

    init(
        store: any SettingsStore,
        logger: Logger,
        makeWorkspace: @escaping @MainActor (Project) -> WorkspaceViewModel
    ) {
        self.store = store
        self.logger = logger
        self.makeWorkspace = makeWorkspace
    }

    /// Whether no project is open.
    var isEmpty: Bool {
        openProjectURLs.isEmpty
    }

    /// Whether the Welcome window should be shown after a project window closed: no project is open and the app is
    /// not quitting.
    var showsWelcome: Bool {
        isEmpty && !isTerminating
    }

    /// The workspace of `project`: the existing one when its URL is already open, otherwise a new one, which is
    /// recorded in the persisted list of open projects.
    func workspace(for project: Project) -> WorkspaceViewModel {
        if let existing = workspaces[project.url] {
            return existing
        }
        let workspace = makeWorkspace(project)
        workspaces[project.url] = workspace
        openProjectURLs.append(project.url)
        logger.info("Opened project window \(project.url.path(percentEncoded: false), privacy: .private)")
        persist()
        onWorkspaceCreated?(project.url)
        return workspace
    }

    /// The workspace of `project` for the project window `window` (a token the window keeps for its lifetime):
    /// `.owner` when no other window shows the project (the first claim opens it, as `workspace(for:)`; a repeated
    /// claim by the same window returns the same workspace), otherwise `.shownElsewhere`.
    func claimWorkspace(for project: Project, window: UUID) -> WorkspaceClaim {
        if let owner = owners[project.url], owner != window {
            logger.info("Project already shown in another window; closing the duplicate")
            return .shownElsewhere
        }
        owners[project.url] = window
        return .owner(workspace(for: project))
    }

    /// The open workspaces, in open order (quitting asks each one with unsaved changes).
    var openWorkspaces: [WorkspaceViewModel] {
        openProjectURLs.compactMap { workspaces[$0] }
    }

    /// The workspace already open for `url`, if any.
    func existingWorkspace(for url: URL) -> WorkspaceViewModel? {
        workspaces[url]
    }

    /// The project `url` closed (its window, or Close Project): closes its workspace (stops its background work, saves
    /// the layout, ends its terminal sessions), forgets it and persists the list, unless the app is quitting. Unknown
    /// URLs are ignored.
    func close(_ url: URL) {
        guard let workspace = workspaces.removeValue(forKey: url) else {
            return
        }
        workspace.close()
        owners[url] = nil
        openProjectURLs.removeAll { $0 == url }
        logger.info("Closed project window \(url.path(percentEncoded: false), privacy: .private)")
        persist()
    }

    /// Moves the open project `url` by `offset` places in `openProjectURLs` (the project rail's order, which ⌥⌘1…9
    /// follow) and persists the new order. A URL that is not open, or a move past either end, does nothing.
    func moveProject(_ url: URL, by offset: Int) {
        guard let index = openProjectURLs.firstIndex(of: url) else {
            return
        }
        let destination = index + offset
        guard offset != 0, openProjectURLs.indices.contains(destination) else {
            return
        }
        openProjectURLs.remove(at: index)
        openProjectURLs.insert(url, at: destination)
        persist()
        onOrderChange?(openProjectURLs)
    }

    /// The app is quitting: closes every workspace and keeps the persisted list, so relaunch restores the windows.
    /// Later window closes do not change the list either. Calling it again does nothing.
    func prepareForTermination() {
        guard !isTerminating else {
            return
        }
        isTerminating = true
        for url in openProjectURLs {
            workspaces[url]?.close()
        }
        let count = openProjectURLs.count
        logger.info("Closed \(count, privacy: .public) project windows for termination")
    }

    private func persist() {
        guard !isTerminating else {
            return
        }
        store.set(openProjectURLs, for: AppSettings.openProjects)
    }
}
