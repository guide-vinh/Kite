# Agent tổng: a default hub folder, no picker (S53)
- **Date:** 2026-11-21
- **Author:** Not recorded.

- **Date / who:** 2026-11-21, Supervisor on the PO's request; implemented by the S53 Peer. Gone-folder fallback
  confirmed by the Supervisor on 2026-11-24.
- **Context:** PO request, 2026-11-21: when the coordinator is clicked and no folder is set up, create a default
  folder and put the template files in it. Before this, Window → Coordinator opened a folder picker on first use. For a folder
  without `CLAUDE.md` it asked a setup question, and a stored project triggered a "looks like a project" alert
  (step 52; 2026-11-19). A stored folder that failed to open was kept (HUB-C, 2026-11-19).
- **Decision:**
  - Window → Coordinator opens no picker and no confirm dialog.
  - It uses the stored folder when that folder has the hub marker (`.claude/skills/agent-tong/SKILL.md`), or has
    neither the marker nor `CLAUDE.md` (a folder chosen in Settings that is not a project).
  - Otherwise (nothing stored, the folder is gone, or it is a project) it uses the default. That is the first of
    `Kite Hub`, `Kite Hub 2` … in the Documents folder from `FileManager` (`CoordinatorHub.defaultFolderName`, at most
    `Limits.coordinatorDefaultHubFolders` = 20) that is a hub, a folder without `CLAUDE.md`, or free (then created).
    A project, or a file with that name, is skipped and never written into.
  - The template is written without asking and create-only: an existing file is kept. The folder is stored only after
    it opens and the template is written. Errors (create, write, no free name) are shown and nothing is stored.
  - **A stored folder that is gone falls back to the default. This supersedes HUB-C's keep-it rule.**
  - A replaced stored folder (a project left untouched, or a folder that is gone) is named once in the hub window's
    banner (`CoordinatorHubNotice`, EN and VI). There is no alert.
  - Settings → General → Choose… keeps its picker and its project check. The setup confirm dialog and its strings
    are removed.
- **Alternatives considered:**
  - (a) Keep the picker and only pre-select a default folder. Rejected: the PO asked for no pointing step at all.
  - (b) Keep a gone stored folder, as HUB-C did for a volume that is not mounted. Rejected: the PO's rule is "not
    pointing at the right folder → make a default". The notice says which folder replaced it, and Settings can point
    back.
  - (c) Write into a stored folder that has its own `CLAUDE.md`. Rejected: a project is never written into (2026-11-19).
  - (d) Show an alert for the replacement. Rejected: the brief asks for a small notice that does not block.
- **Consequences:**
  - The first click always ends in a running coordinator, unless the disk refuses the folder.
  - A user whose hub sits on an unmounted volume gets `Kite Hub` instead and is told once. They change it back in
    Settings.
  - `Kite Hub` may appear in Documents without being asked for.
  - Spec FR-TERM-90; tests `AppTests/CoordinatorDefaultHubTests.swift` and `AppTests/CoordinatorLauncherTests.swift`.
