import CoreKit
import Foundation

/// The one choke point every project open goes through (File → Open Folder… and Open Recent, the rail's "+" and
/// recents, the Welcome window, the project switcher's recents, a folder dropped on the Dock icon or `open -a`), via
/// `ProjectWindowPresenter`:
/// - a project already in a window becomes that window's active project and the window comes forward;
/// - otherwise, with `AppSettings.projectOpenTarget` = current window and a project window on screen, it joins the
///   current window (the project window that was key last; at a cold launch, before any window has a view, the first
///   restored window) and becomes its active project;
/// - otherwise it gets a window of its own (also with "current window" when no project window exists).
@MainActor
final class ProjectWindowRouter {
    let windows: ProjectWindowsModel
    private let settings: any SettingsStore
    /// Brings a project window with a view forward (`AppKitProjectWindowSwitcher`; a recorder in tests).
    let bringForward: @MainActor (ProjectWindowID) -> Void
    /// Opens the project window scene for an id, for opens that come from outside any view (the Dock). Installed by
    /// the windows' views from their `openWindow` action; `nil` until one appeared.
    var windowOpener: (@MainActor (ProjectWindowID) -> Void)?
    /// Opens (or focuses) the Welcome window from outside any view; installed with `windowOpener`.
    var welcomeOpener: (@MainActor () -> Void)?
    /// Whether a project window is minimised to the Dock (`AppKitProjectWindowSwitcher`).
    var isMinimized: @MainActor (ProjectWindowID) -> Bool = { _ in false }
    /// Whether a project may open: `false` while the launch's Terms & Conditions are not accepted (TERMS), so no
    /// project window appears before them. While it is, `placeFromSystem(_:)` and `ProjectWindowPresenter.present(_:)`
    /// hold the project (`heldOpens`) until `releaseHeldOpens()` (Accept) or `discardHeldOpens()` (Quit Kite).
    var isOpenAllowed: @MainActor () -> Bool = { true }
    /// The projects opened while `isOpenAllowed` was `false`, in order, once each.
    private(set) var heldOpens: [URL] = []

    init(
        windows: ProjectWindowsModel,
        settings: any SettingsStore,
        bringForward: @escaping @MainActor (ProjectWindowID) -> Void
    ) {
        self.windows = windows
        self.settings = settings
        self.bringForward = bringForward
    }

    /// Places `url` (a validated, canonical project folder) as described above.
    func place(_ url: URL) -> ProjectWindowPlacement {
        if let id = windows.window(containing: url) {
            windows.activate(url, in: id)
            return front(id)
        }
        if settings.value(for: AppSettings.projectOpenTarget) == .currentWindow,
           let current = windows.currentWindow ?? windows.restoredWindowAwaitingView
        {
            windows.add(url, to: current)
            return front(current)
        }
        return .openWindow(windows.makeWindow(with: url))
    }

    /// `place(_:)` for an open that comes from outside a view: a window to open goes to `windowOpener`.
    func placeFromSystem(_ url: URL) {
        guard isOpenAllowed() else {
            hold(url)
            return
        }
        if case let .openWindow(id) = place(url) {
            windowOpener?(id)
        }
    }

    /// Keeps `url` for after the terms are accepted (once, in order).
    func hold(_ url: URL) {
        if !heldOpens.contains(url) {
            heldOpens.append(url)
        }
    }

    /// Opens every held project (Accept), through `placeFromSystem(_:)`.
    func releaseHeldOpens() {
        let held = heldOpens
        heldOpens = []
        held.forEach(placeFromSystem)
    }

    /// Forgets the held projects (Quit Kite).
    func discardHeldOpens() {
        heldOpens = []
    }

    private func front(_ id: ProjectWindowID) -> ProjectWindowPlacement {
        guard windows.hasView(id) else {
            return .openWindow(id)
        }
        bringForward(id)
        return .shown(id)
    }
}
