# The Coordinator icon shows the Claude Code session that already runs in the hub folder
- **Date:** 2026-12-08
- **Author:** Supervisor (PO full authority 2026-11-24), brief HUBICON; recorded by the Peer

- **Context:** PO 2026-12-08: after the hub folder was changed, a click on the icon started a new Claude session although
  one was already running. Kite knew only the tab it had started itself as `agent-tong`; a `claude --continue` typed by
  hand in the new hub was not recognised. The icon's state came from the first open project with such a tab, so it could
  show the old hub's.
- **Decision:** the icon, Window → Coordinator and its shortcut open the stored hub folder's project and take the first
  that exists: (1) the coordinator's tab, when Claude Code runs in it; (2) another tab of that project whose shell is in
  the hub folder itself and runs Claude Code, asked at the press: the tab in use, else the most recently used; (3) the
  coordinator's tab with an idle shell, where the line is typed; (4) a new tab. A coordinator's tab that is busy with
  another program or still starting is only selected, when (2) finds nothing.
  - The tab found by (2) becomes the project's one coordinator tab (`TerminalTabsViewModel.adoptedCoordinatorTabID`, kept
    in the tab's record). It is a mark of its own: `claudeSessionName` stays what Kite started the session with, so the
    tab is not shown or numbered as `agent-tong`. It gets that name once Kite types the line there.
  - A tab found by (2) in which the user later runs Claude Code for another folder stops being the coordinator's.
  - Nothing is typed into a running session. A session in the old hub folder keeps running and is not focused.
  - The icon's state comes from the stored hub folder's project only.
  - Codex does not count. Folders compare with symlinks resolved, without the trailing `/` and the Unicode form.
- **Alternatives considered:** setting `claudeSessionName` on the found tab: rejected, it would claim a name the session
  does not have, and two tabs could carry it. Using the rail's cached probe: rejected, it can be a round old, so a session
  that just started or ended would be judged wrongly. Counting subfolders: rejected, Claude Code there reads other
  instructions and is usually not the hub's session.
- **Consequences:** a session started by hand has no `--add-dir` list; Kite does not add one. The folder is the tab's
  shell's, so `(cd /elsewhere && claude)` in a hub shell counts as the hub's. Sessions outside Kite are not found.
