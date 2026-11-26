# User decisions: project rail (fast project switching)
- **Date:** 2026-11-03
- **Author:** User (per the title)

- **Problem (user):** with many projects open, switching with ⌘` is slow; wants a sidebar of projects to click.
- **Design:** `docs/design/project-rail/` (pen file, 7 renders, `spec.md`).
- **Decisions (user):**
  1. Architecture: Option 2 in two steps — step A: rail UI on today's one-window-per-project model; step B: one host window that swaps workspaces in place, plus "Open in New Window".
  2. Rail lists open projects only (no pinning); recents through the clock button and ⌃⌘P.
  3. Default: collapsed (52 pt) and always visible, even with one project.
  4. Claude waiting while Kite is in the background: bell badge on the tile only (no Dock bounce, no notification).
- **Supervisor choices (from spec, not yet user-checked):** ⌥⌘1…9 go to project, ⌘`/⌘⇧` next/previous project, ⌃⌘P quick switcher. Must be checked against the step-25 JetBrains keymap table before coding.
