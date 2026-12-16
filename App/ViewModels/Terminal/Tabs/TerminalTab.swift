import AppKit
import CoreKit
import Foundation
import Observation
import TerminalKit
import TerminalUI

/// One slot of the terminal panel: the session running in it, or why there is none.
///
/// The tab keeps its `id` (and its position in the panel) across restarts; only the session and view change. The
/// session's life (make, show, start, fail, exit, restart, end) is its `surface`'s (TEMB step 3); the tab adds Kite's
/// own state: the bell, agents, custom name and what is remembered for the next launch.
@MainActor
@Observable
final class TerminalTab: Identifiable {
    let id = UUID()
    /// Where the shell starts (also after a restart); `nil` = the project root.
    let workingDirectory: URL?
    /// Runs the tab's session (`TerminalTabsViewModel+Surface` wires each new session's callbacks into the panel).
    let surface: TerminalSurface
    /// The current session; `nil` when starting failed.
    var session: (any TerminalSession)? {
        surface.session
    }

    /// The session's view, already cast to `NSView`. Owned by the session; the panel only hosts it.
    var hostedView: NSView? {
        surface.hostedView
    }

    /// Whether the tab is shown in the editor area's tab strip instead of the terminal panel (TERMTAB); set only by
    /// `TerminalTabsViewModel+Placement`. The session, its view and every state below go with the tab either way.
    var isInEditorArea = false

    /// Why the tab has no running shell; shown in place of the terminal.
    var error: TerminalPanelError? {
        surface.error
    }

    /// How the current session's shell ended; `nil` while it runs.
    var exitStatus: TerminalExitStatus? {
        surface.exitStatus
    }

    /// The visual bell (flash count and mark; rate limit in `TerminalBellState`). Only a change is written, so a bell
    /// stream redraws nothing while it is rate-limited.
    private(set) var bell = TerminalBellState()
    /// The current session's shell integration status as last reported (brief 49 Peer 4): observable, so the menu's
    /// prompt and output items follow it.
    private(set) var shellIntegrationStatus: ShellIntegrationStatus = .off
    /// Whether the current session's view can move through a scrollback (KX-03; `false` on the alternate screen), as
    /// last read after its output: observable, so the menu's scrollback items follow it. Written only when it changes.
    private(set) var canMoveViewport = false
    /// Working, needs you or idle (step 50 A3, `TerminalTabsViewModel+AgentState`): observable, written only when it
    /// changes, so output that only refreshes the stale clock redraws nothing.
    private(set) var agentState: TerminalAgentState = .idle
    /// The state machine behind `agentState`.
    @ObservationIgnored private(set) var agentTracker = TerminalAgentTracker()
    /// When `agentState` last changed (step 51, the menu bar's row time); `nil` since the last attach or failure. Not
    /// observed: it changes only with `agentState`, which is.
    @ObservationIgnored private(set) var agentStateSince: ContinuousClock.Instant?
    /// The first probe round that saw an AI agent in this tab's foreground (`TerminalTabsViewModel+Claude`); `nil`
    /// while none runs, and since the last attach or failure. Not observed: it changes only with the panel's agent
    /// tab ids, which are.
    @ObservationIgnored var agentSeenSince: ContinuousClock.Instant?
    /// What the AI tool's own files said of this tab's agent at the last probe round (step 52, FR-TERM-89,
    /// `+AgentFacts`); `nil` when unknown, not asked (the menu bar is off) or no agent runs. Observable, written only
    /// when it changes.
    private(set) var agentFacts: AgentSessionFacts?
    /// The agent's context over time (G6, `AgentContextSampler`), memory only. Observable, written only when a sample
    /// is added or the series starts over.
    private(set) var contextSamples: [AgentContextSample] = []
    @ObservationIgnored private var contextSampler = AgentContextSampler()
    /// The current session's last output (step 52, the menu bar's "working" fallback and row time). Not observed: it
    /// changes with every chunk, and the menu bar reads it when it draws.
    @ObservationIgnored var lastOutputAt: ContinuousClock.Instant?
    /// Waits for the current session's next output (the Chat composer's paste, CHATSEND); fed with `lastOutputAt`.
    @ObservationIgnored let outputWatch = TerminalOutputWatch()

    /// The name of the shell the tab runs ("zsh"), recorded at each attach; `nil` before the first session.
    private(set) var shellName: String?
    /// The name the user gave the tab (Rename Tab, FR-TERM-17); `nil`: the automatic title. Wins over the session's
    /// title changes and survives a restart of the shell. A plain value, readable from outside the view (a later step
    /// persists it).
    private(set) var customName: String?
    /// The shell's folder at its last successful read (`TerminalTabsViewModel+Restore`); `nil` until then. Remembered
    /// for the next launch; nothing on screen reads it.
    @ObservationIgnored var lastKnownFolder: URL?
    /// The file this tab's output was saved to at the last project close or quit (`+Scrollback`, FR-TERM-25); `nil`
    /// when none is saved. Remembered in the tab's record; nothing on screen reads it.
    @ObservationIgnored var scrollbackID: UUID?
    /// The output read back for this tab at restore, shown above its first shell's prompt and then dropped
    /// (`takeRestoredScrollback()`): a restart of the shell does not show it again.
    @ObservationIgnored var restoredScrollback: TerminalSavedScrollback?
    /// The session name Kite started Claude Code with in this tab (`claude --name`, step 52: a project's Supervisor,
    /// or the coordinator); `nil` for every other tab. Remembered in the tab's record, so a restored tab keeps it.
    @ObservationIgnored var claudeSessionName: String?
    /// `true` from an AI session's start (its line typed or held) until the probe first sees an agent in the foreground
    /// (`+Claude`): the coordinator's line is not typed again meanwhile (`+Coordinator`), since the shell may still be
    /// about to run it. Every attach (a restart, which types nothing) clears it.
    @ObservationIgnored var isAwaitingAgent = false
    /// The AI session running in this tab (G4, `TerminalTabsViewModel+Resume`): its kind from the probe rounds, its id
    /// from the facts; `nil` while none runs, and since the last attach or failure. Remembered in the tab's record, so
    /// the next launch offers Resume. Nothing on screen reads it.
    @ObservationIgnored var runningAgent: TerminalAgentResume?
    /// The agent process whose launch options `runningAgent` holds (RCRESUME, `+AgentFacts`): its arguments do not
    /// change while it runs, so they are read once per process. Memory only.
    @ObservationIgnored var launchOptionsProcess: AgentProcessIdentity?
    /// What that process's arguments said (`nil`: unread), so the pid file's Remote Control (RCRESUME2), read on
    /// every probe, is added to the same arguments each time. Memory only.
    @ObservationIgnored var launchArguments: AgentLaunchOptions?
    /// The restored tab's Resume offer (G4): the session its record names, until the user resumes or dismisses it, or
    /// an agent runs in the tab. Kept across shell restarts; observable, the offer bar follows it.
    var resumeOffer: TerminalAgentResume?
    /// The AI session's baseline (FR-GIT-21, `TerminalTabsViewModel+SessionBaseline`); `nil` for a tab that never ran
    /// an agent. Memory only: it goes with the tab. Observable: the Changes panel's session target follows it.
    var sessionBaseline: AISessionBaselineState?

    /// Follows the session's title (observable, so SwiftUI updates the tab without polling).
    var title: String {
        session?.title ?? String(localized: "terminal.tab.defaultTitle", table: "Terminal")
    }

    /// What the pill and the overflow menu show: the custom name, else the session title without its leading
    /// "<shell> — " (`TerminalTabDisplayTitle`).
    var displayTitle: String {
        customName ?? TerminalTabDisplayTitle.make(sessionTitle: title, shellName: shellName)
    }

    /// The custom name if any, else the full session title (prompts that name the tab).
    var nameForPrompts: String {
        customName ?? title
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

    /// - Parameter surface: runs the tab's sessions; the tab follows each one it shows and each failure.
    init(workingDirectory: URL?, surface: TerminalSurface) {
        self.workingDirectory = workingDirectory
        self.surface = surface
        surface.onSessionAttached = { [weak self] session, environment in
            self?.didAttach(session, shellName: environment.shell?.lastPathComponent)
        }
        surface.onFailure = { [weak self] _ in
            self?.didFail()
        }
    }

    /// The restored output, once: later calls return `nil`.
    func takeRestoredScrollback() -> TerminalSavedScrollback? {
        defer { restoredScrollback = nil }
        return restoredScrollback
    }

    /// Sets (or, with an empty or blank `name`, clears) the tab's custom name.
    func rename(to name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        customName = trimmed.isEmpty ? nil : trimmed
    }

    /// The surface shows `session` now (it cleared its error and exit status): Kite's state of the previous session
    /// starts over. The custom name stays.
    /// - Parameter shellName: the shell the session runs (a name or a path), for the display title's prefix rule.
    private func didAttach(_ session: any TerminalSession, shellName: String?) {
        self.shellName = shellName.map(TerminalTabDisplayTitle.baseName)
        bell = TerminalBellState()
        isAwaitingAgent = false
        shellIntegrationStatus = session.shellIntegrationStatus
        canMoveViewport = session.canMoveViewport
        resetAgent()
    }

    /// Records the shell integration status of the session with `sessionID`; ignored for a session this tab no longer
    /// shows.
    func noteShellIntegration(_ status: ShellIntegrationStatus, sessionID: UUID) {
        guard session?.id == sessionID, status != shellIntegrationStatus else {
            return
        }
        shellIntegrationStatus = status
    }

    /// Records whether the view of the session with `sessionID` can move through a scrollback; ignored for a session
    /// this tab no longer shows.
    func noteViewportMovable(_ movable: Bool, sessionID: UUID) {
        guard session?.id == sessionID, movable != canMoveViewport else {
            return
        }
        canMoveViewport = movable
    }

    /// The surface shows an error now and has no session: Kite's state of the previous session starts over.
    private func didFail() {
        bell = TerminalBellState()
        shellIntegrationStatus = .off
        canMoveViewport = false
        resetAgent()
    }

    /// Changes the agent state machine; `agentState` is written only when the state changed, and `now` then becomes
    /// `agentStateSince`.
    func updateAgent(now: ContinuousClock.Instant, _ change: (inout TerminalAgentTracker) -> Void) {
        change(&agentTracker)
        let state = agentTracker.state
        if state != agentState {
            agentState = state
            agentStateSince = now
        }
    }

    /// Records the agent's facts; only a change is written.
    func noteAgentFacts(_ facts: AgentSessionFacts?) {
        if facts != agentFacts {
            agentFacts = facts
        }
    }

    /// Records one reading of the agent's context for the session `key` names (G6); `samples` is written only on a
    /// change.
    func noteContextSample(_ usage: AgentContextUsage?, key: AgentContextSeriesKey, now: ContinuousClock.Instant) {
        if contextSampler.record(usage, key: key, now: now) {
            contextSamples = contextSampler.samples
        }
    }

    /// No agent session to follow: its context series is forgotten.
    func forgetContextSamples() {
        if contextSampler.reset() {
            contextSamples = []
        }
    }

    /// A new session, or none: the state machine starts over and the agent's times and facts are forgotten.
    private func resetAgent() {
        agentTracker = TerminalAgentTracker(staleInterval: agentTracker.staleInterval)
        if agentState != .idle {
            agentState = .idle
        }
        agentStateSince = nil
        agentSeenSince = nil
        lastOutputAt = nil
        runningAgent = nil
        launchOptionsProcess = nil
        launchArguments = nil
        noteAgentFacts(nil)
        forgetContextSamples()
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
}
