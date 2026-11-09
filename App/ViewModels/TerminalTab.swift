import AppKit
import CoreKit
import Foundation
import Observation
import TerminalKit

/// One slot of the terminal panel: the session running in it, or why there is none.
///
/// The tab keeps its `id` (and its position in the panel) across restarts; only the session and view change.
@MainActor
@Observable
final class TerminalTab: Identifiable {
    let id = UUID()
    /// Where the shell starts (also after a restart); `nil` = the project root.
    let workingDirectory: URL?
    /// The current session; `nil` when starting failed.
    private(set) var session: (any TerminalSession)?
    /// The session's view, already cast to `NSView`. Owned by the session; the panel only hosts it.
    private(set) var hostedView: NSView?
    /// Why the tab has no running shell; shown in place of the terminal.
    private(set) var error: TerminalPanelError?
    /// How the current session's shell ended; `nil` while it runs.
    private(set) var exitStatus: TerminalExitStatus?
    /// The visual bell (flash count and mark; rate limit in `TerminalBellState`). Only a change is written, so a bell
    /// stream redraws nothing while it is rate-limited.
    private(set) var bell = TerminalBellState()

    /// Follows the session's title (observable, so SwiftUI updates the tab without polling).
    var title: String {
        session?.title ?? String(localized: "terminal.tab.defaultTitle", table: "Terminal")
    }

    var errorMessage: String? {
        error?.errorDescription
    }

    /// `true` once the current session's shell has ended (the tab shows the exited marker).
    var hasExited: Bool {
        exitStatus != nil
    }

    /// `true` while a session is attached and its shell has not ended (the tab shows the running dot).
    var isRunning: Bool {
        session != nil && exitStatus == nil
    }

    var exitMessage: String? {
        exitStatus.map(TerminalExitText.message(for:))
    }

    init(workingDirectory: URL? = nil) {
        self.workingDirectory = workingDirectory
    }

    /// Shows `session` in this tab, replacing any previous session, error or exit status.
    func attach(session: any TerminalSession, view: NSView) {
        self.session = session
        hostedView = view
        error = nil
        exitStatus = nil
        bell = TerminalBellState()
    }

    /// Shows `error` in this tab; the tab then has no session.
    func fail(with error: TerminalPanelError) {
        session = nil
        hostedView = nil
        exitStatus = nil
        self.error = error
        bell = TerminalBellState()
    }

    /// Records one bell of the current session (see `TerminalBellState.ring`).
    func ringBell(visibility: TerminalBellVisibility, reduceMotion: Bool, now: ContinuousClock.Instant) {
        var next = bell
        next.ring(visibility: visibility, reduceMotion: reduceMotion, now: now)
        if next != bell {
            bell = next
        }
    }

    /// The tab came into view, or the user typed in it.
    func clearBellMark() {
        if bell.isMarked {
            bell.clearMark()
        }
    }

    /// Records the exit of the session with `sessionID`; ignored for a session this tab no longer shows.
    func sessionDidExit(sessionID: UUID, status: TerminalExitStatus) {
        guard session?.id == sessionID else {
            return
        }
        exitStatus = status
    }
}
