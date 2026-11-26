# G5: linked worktrees are grouped under their main repo on the rail (G5 Lead; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G5 Lead; Supervisor, PO full authority 2026-11-24

- *Context:* Each worktree opens as its own project. The rail can show them as ordinary tiles marked as worktrees
  (variant A) or as children under the main repo's tile (variant B). Both were built behind a switch and rendered
  collapsed and expanded in `kiteSky-medium-light` and `kiteSky-extraLarge-dark` (G5-C phase 1).
- *Decision:* Variant B. In the expanded rail each worktree is an indented row under its main repo with its branch
  name in full; in the collapsed rail smaller child tiles join the parent tile and take its avatar colour. A worktree
  whose main repo is not open shows as its own marked tile. Drag moves the group as one; a child stays in its group.
  A child tile shows at most two marks (agent state first); the rest is in the expanded row and the accessibility
  label.
- *Alternatives considered:*
  - A, own projects with a branch glyph and "harbor · ai-session-1" text. Rejected: the glyph crowds the agent and bell
    marks on a collapsed tile, and the repo prefix cuts the branch name in the expanded row.
  - A disclosure (collapsible group). Rejected: hides running agents; the rail's job is to show them at a glance.
- *Consequences:*
  - Rail order and drag rules gain a group level; the overflow "+N" counts children like tiles (never a cut tile).
  - The main repo's tile colour identifies its worktrees; two repos with the same colour remain told apart by group.
