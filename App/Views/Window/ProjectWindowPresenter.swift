import Foundation
import SwiftUI

/// The one place that opens and dismisses Kite's windows (used by `ProjectCommands`, the Welcome window, the rail's
/// footer and the project windows). Built from the SwiftUI window actions of the caller's environment and the app's
/// `ProjectWindowRouter` (`\.projectWindowRouter`; `nil` in renders, which open nothing).
///
/// Every project open goes through the router (`ProjectWindowRouter.place(_:)`): into the window that already holds
/// it, into the current window, or into a new window, which is opened here. `openWindow(id:value:)` orders an existing
/// window presenting the same id to the front instead of creating a second one.
@MainActor
struct ProjectWindowPresenter {
    let openWindow: OpenWindowAction
    let dismissWindow: DismissWindowAction
    let router: ProjectWindowRouter?

    /// Shows `project` where the router puts it and dismisses the Welcome window. While the launch's Terms & Conditions
    /// are not accepted, the router holds it and opens it after Accept.
    func present(_ project: Project) {
        guard let router else {
            return
        }
        guard router.isOpenAllowed() else {
            router.hold(project.url)
            return
        }
        if case let .openWindow(id) = router.place(project.url) {
            openWindow(id: AppEnvironment.projectWindowID, value: id)
        }
        dismissWindow(id: AppEnvironment.welcomeWindowID)
    }

    /// Opens (or focuses) the windows `ids` (launch restore); dismisses the Welcome window when at least one was
    /// opened.
    func open(_ ids: [ProjectWindowID]) {
        guard !ids.isEmpty else {
            return
        }
        for id in ids {
            openWindow(id: AppEnvironment.projectWindowID, value: id)
        }
        dismissWindow(id: AppEnvironment.welcomeWindowID)
    }

    /// Lets the router open windows for opens that come from outside a view (the Dock), through this caller's
    /// `openWindow`.
    func installWindowOpener() {
        let (openWindow, dismissWindow) = (openWindow, dismissWindow)
        router?.windowOpener = { id in
            openWindow(id: AppEnvironment.projectWindowID, value: id)
            dismissWindow(id: AppEnvironment.welcomeWindowID)
        }
        router?.welcomeOpener = { openWindow(id: AppEnvironment.welcomeWindowID) }
    }

    /// Opens (or focuses) the Welcome window.
    func showWelcome() {
        openWindow(id: AppEnvironment.welcomeWindowID)
    }
}
