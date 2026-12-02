# The coordinator explains itself before its first start
- **Date:** 2026-12-02
- **Author:** Supervisor (PO full authority 2026-11-24), on the PO's report; recorded by the HUBINTRO Peer

- **Context:** The PO did not understand what the rail's Coordinator ("Agent tổng") button is, nor what a click does.
  Since S53 (`2026-11-21-agent-tong-a-default-hub-folder-no-picker.md`) a first click asks nothing: it silently creates
  `Documents/Kite Hub`, writes the hub template, opens a new project window and starts Claude Code there. "No question"
  removed a folder picker, but it also removed the only moment the app could say what the coordinator is.
- **Decision:** Until the coordinator was started from it once (`AppSettings.coordinatorIntroduced`, default `false`),
  the rail tile, Window → Coordinator and ⌃⌥⌘A show a short sheet (`CoordinatorIntroSheet`, via
  `CoordinatorIntroViewModel` and `CoordinatorIntroDialogs` in the triggering project window, else the frontmost one,
  else the Welcome window): what the coordinator is, how it is used, the hub folder Start opens (the real path with `~`,
  computed without creating anything: `CoordinatorLauncher.plannedHubFolder`, `CoordinatorDefaultHubLocator.plannedFolder`)
  with Change… (Settings' `CoordinatorFolderChooser`, so a project is turned down), Cancel (Esc) and Start (Return).
  Cancel starts and writes nothing, so no folder is created. Start runs S53's launch unchanged (with the changed folder,
  if any) and sets the flag once the hub opened; later triggers launch at once. S53 still holds for everything after
  that first start: no picker, the default hub when nothing valid is stored. Send to Coordinator… (G9) keeps launching
  directly: it has its own sheet. Also: the tile shows the coordinator tab's state with the pills' marks
  (`CoordinatorTileState`: agent colour, working ring, attention dot; read from existing tab facts, no new polling);
  the tooltip says what it is in one sentence; Settings' coordinator row gets the same one-line hint; the hub's
  terminal shows a one-time dismissible "Try: …" hint (`AppSettings.coordinatorHubHintDismissed`).
- **Alternatives considered:** A popover anchored to the tile: it cannot show for the menu item or its key from the
  Welcome window, so one sheet everywhere (as Send to Coordinator…). Setting the flag inside the launcher (so G9's
  launch counts too): the introduction's VM owns it, so a failed start shows it again; a G9-only user sees it once.
  A "Show introduction again" item: not needed (brief).
- **Consequences:** Existing users (the PO included) see the introduction once. Change…'s folder is stored only by a
  successful Start. Watch that the tile's agent colour reads as "running" next to the projects' own Claude badges.
