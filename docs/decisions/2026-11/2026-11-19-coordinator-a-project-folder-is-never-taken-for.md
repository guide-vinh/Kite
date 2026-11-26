# Coordinator: a project folder is never taken for the hub (Supervisor design choice)
- **Date:** 2026-11-19
- **Author:** Supervisor design choice

- **A folder is the coordinator hub only when it has `.claude/skills/agent-tong/SKILL.md` (the template's skill,
  `CoordinatorHubFolderState.markerPath`). A folder with neither the marker nor `CLAUDE.md` may become the hub (the
  existing confirm-and-write flow). A folder with its own `CLAUDE.md` and no marker is a project:** Kite shows "“…”
  looks like a project, not the coordinator hub" with Choose Another Folder… (default) and Cancel, and never writes
  into it, stores it or starts the coordinator there. The check runs on the first-use pick, on the stored folder at
  each Window → Coordinator (a stored project is forgotten) and on Settings → General → Choose…. The panel says "not a
  project folder" and opens in the folder holding the current window's active project. Reason: the PO picked their
  project folder on first use; Kite saw its `CLAUDE.md`, took it as set up and started `agent-tong` there without the
  coordinator skill, with no warning.
