import Foundation
import SwiftUI

/// The one place that opens and dismisses Kite's windows (used by `ProjectCommands`, the Welcome window and the
/// project windows). Built from the SwiftUI window actions of the caller's environment.
///
/// `openWindow(id:value:)` orders an existing window presenting the same value to the front instead of creating a
/// second one, so opening a project that is already open focuses its window (and `WorkspaceRegistry` would hand a
/// second window the same workspace anyway).
@MainActor
struct ProjectWindowPresenter {
    let openWindow: OpenWindowAction
    let dismissWindow: DismissWindowAction

    /// Opens (or focuses) the window of `project` and dismisses the Welcome window.
    func present(_ project: Project) {
        present([project.url])
    }

    /// Opens (or focuses) the windows of `urls` (canonical project URLs, in order); dismisses the Welcome window
    /// when at least one was opened.
    func present(_ urls: [URL]) {
        guard !urls.isEmpty else {
            return
        }
        for url in urls {
            openWindow(id: AppEnvironment.projectWindowID, value: url)
        }
        dismissWindow(id: AppEnvironment.welcomeWindowID)
    }

    /// Opens (or focuses) the Welcome window.
    func showWelcome() {
        openWindow(id: AppEnvironment.welcomeWindowID)
    }

    /// Closes the project window presenting `url`.
    func dismissProjectWindow(_ url: URL) {
        dismissWindow(id: AppEnvironment.projectWindowID, value: url)
    }
}
