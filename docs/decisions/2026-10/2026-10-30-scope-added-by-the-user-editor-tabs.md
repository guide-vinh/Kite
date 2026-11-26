# Scope added by the user: editor tabs
- **Date:** 2026-10-30
- **Author:** User (per the title)

- **Decision (user):** files open as tabs in the editor area.
- **Supervisor choices:**
  - VS Code-style preview tab: a single click opens or reuses one preview tab (italic title). Editing it, double-clicking, or pressing Return keeps it.
  - Opening a file that already has a tab focuses that tab.
  - Each tab keeps its own undo, selection, scroll and dirty state.
  - Open tabs are restored per project when the app relaunches.
