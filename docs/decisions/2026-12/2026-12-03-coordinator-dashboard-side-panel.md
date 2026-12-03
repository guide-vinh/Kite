# The Coordinator dashboard is a side panel in the hub's window, read only, from local files and the sessions board
- **Date:** 2026-12-03
- **Author:** PO approved option A (HUBV2 design, 2026-12-03); implementation choices by the HUBV2 Lead

- **Context:** The PO runs several projects through the Coordinator ("agent tổng") and wants to see every project
  Supervisor and every decision waiting while talking to it. HUBV2's proposal offered a side panel (A), an overlay card
  (B) and a dashboard tab (C); the PO approved A with two fixes: no project listed twice, and the dark Working chip on
  the selected row (4.28:1) must reach 4.5:1. CLAUDE.md §3–§6 (no network, read only, no transcripts, typed errors,
  constants, String Catalog).
- **Decision:**
  - `HubDashboardHost` wraps the workspace's split view in `WorkspaceView`; only the workspace whose project is
    `AppSettings.aiCoordinatorFolder` (`HubDashboardViewModel.isHub`) gets the panel, on the trailing side as a
    floating card in the shell's gutter, with a drag edge (`HubDashboardResizeHandle`, clamped
    `Layout.hubDashboardMinWidth…MaxWidth`, VoiceOver adjustable). Too narrow (`HubDashboardPlacement`: the workspace
    keeps `Layout.hubDashboardWorkspaceMinWidth`) it steps aside to a strip whose button shows it over the terminal.
  - Data, read only and local: the hub's `projects.md` and `ledger.md` and each listed project's `docs/slp/STATUS.md`
    (`FileManagerHubDashboardReader`, an actor; files over `Limits.hubDashboardMaxFileBytes` are not read), parsed by
    pure, tested types (`HubMarkdownTable`, `HubProjectsFile`, `HubLedgerFile`, `HubStatusFile`); live state from the
    sessions board's source (`HubLiveSessions`: the agent tab started under the project's `session name`, else in its
    folder an agent tab shown with that name; the Coordinator's own tab never counts). Rows that are not understood
    and ledger lines of unlisted projects are shown as text ("Other lines"), never dropped. Every file not read shows a
    one-line reason. Nothing of a transcript, terminal output or tool input is read.
  - Merge (`HubSupervisorState.state`): STATUS blocked → Blocked; STATUS waiting-PO or live needs you/error → Needs
    you; live working → Working; no live tab → Not open; else Idle. Age = STATUS.md's modification date, else its
    `last update:`.
  - No double listing: a project with a decision (ledger `decisions waiting`, else STATUS `decisions waiting:`, the
    same text once) is a decision card at the top that carries its state chip, task, branch and actions, and is left
    out of the Supervisors list.
  - Refresh: read when a panel appears and after every change the workspaces' FSEvents watcher reports in the hub and
    each existing `docs/slp/` (`Timing.hubDashboardRefreshDebounce`), one read at a time; nothing is read or watched
    while no panel is visible. The panel counts as a visible sessions board (its tick and the agent facts). A failed
    watch says so in the footer; Refresh tries again.
  - Actions (`HubDashboardAction`, through `HubDashboardActions` wired in `AppEnvironment+HubDashboard`): Answer in
    Coordinator types one localized draft line at the Coordinator's Claude Code prompt (`typeCoordinatorPointer`,
    never Return; when Claude Code does not run there it starts the Coordinator first, Window → Coordinator's path, and
    types the draft once its prompt is ready, `HubHandoffPointerWait`; not ready in time: the hub banner says so,
    `HubDashboardError`); Jump to Session (the
    board's router); Open Project (picker + window router); Send to Coordinator… (the existing G9 sheet); Start
    Supervisor (`HubSupervisorStarter`: opens the project, then New AI Session once its environment is ready).
  - Rows select on click and then show their actions (no hover reveal, nothing moves under the pointer); a Supervisor
    that does not run always shows Start Supervisor; all actions are in the context menu and VoiceOver's actions.
  - Chip contrast: `HubDashboardChipStyle` keeps the sessions board's chip colours and draws every chip on an opaque
    `ContentBackground` base, so no plate under it (selected row, decision card) lowers its contrast;
    `HubDashboardChipStyleTests` checks 4.5:1 for every state on every plate, every theme, light and dark. The shared
    colour tokens are unchanged, so the menu bar and the board keep their look.
  - Window → Coordinator Dashboard, ⌃⌥⌘D in both presets (`ShortcutAction.toggleCoordinatorDashboard`), enabled only in
    the hub's window; visibility per hub (`AppSettings.coordinatorDashboardHiddenHubs`, shown by default), width once
    (`AppSettings.coordinatorDashboardWidth`). Showing, hiding and resizing are not animated, so Reduce Motion has
    nothing to reduce (the working ring is the board's own).
- **Alternatives considered:** B (overlay card) and C (dashboard tab), rejected by the PO's choice of A. Changing the
  shared `AccentSoft`/`AccentText` tokens for the chip: it would move the menu bar's and the board's look for a plate
  only the dashboard has. A hover-revealed actions line (the mockup): it moves the rows under the pointer. Reading the
  hub through the Coordinator's session: needs the transcript, which the privacy rules forbid.
- **Consequences:** The panel is in the hub's window only; other windows keep ⌃⌥⌘S. A project whose Supervisor was
  started without `--name` (Settings → AI agents → name sessions off) is matched only by its shown name in its folder.
  Start Supervisor uses the `session name` of `projects.md` as is when it lists one (also while Settings turns
  naming off: the Coordinator messages Supervisors by that name) and its optional `agent` column's agent; otherwise
  New AI Session's folder-name rule and the last-used agent (Supervisor decision 2026-12-03). Visibility is per hub folder, which is per hub window as long as the hub sits in
  one window.
