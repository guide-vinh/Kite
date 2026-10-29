import AppKit
import CoreKit
import Foundation
import Observation

/// One slot of the terminal panel: the session running in it, or why there is none.
///
/// The tab keeps its `id` (and its position in the panel) across restarts; only the session and view change.
@MainActor
@Observable
final class TerminalTab: Identifiable {
    let id = UUID()
    /// The current session; `nil` when starting failed.
    private(set) var session: (any TerminalSession)?
    /// The session's view, already cast to `NSView`. Owned by the session; the panel only hosts it.
    private(set) var hostedView: NSView?
    /// Why the tab has no running shell; shown in place of the terminal.
    private(set) var error: TerminalPanelError?
    /// How the current session's shell ended; `nil` while it runs.
    private(set) var exitStatus: TerminalExitStatus?

    /// Follows the session's title (observable, so SwiftUI updates the tab without polling).
    var title: String {
        session?.title ?? String(localized: "terminal.tab.defaultTitle", table: "Terminal")
    }

    var errorMessage: String? {
        error?.errorDescription
    }

    var exitMessage: String? {
        exitStatus.map(TerminalExitText.message(for:))
    }

    /// Shows `session` in this tab, replacing any previous session, error or exit status.
    func attach(session: any TerminalSession, view: NSView) {
        self.session = session
        hostedView = view
        error = nil
        exitStatus = nil
    }

    /// Shows `error` in this tab; the tab then has no session.
    func fail(with error: TerminalPanelError) {
        session = nil
        hostedView = nil
        exitStatus = nil
        self.error = error
    }

    /// Records the exit of the session with `sessionID`; ignored for a session this tab no longer shows.
    func sessionDidExit(sessionID: UUID, status: TerminalExitStatus) {
        guard session?.id == sessionID else {
            return
        }
        exitStatus = status
    }
}
