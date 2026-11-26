# G5: a new worktree goes in a `<repo>-worktrees` sibling folder; removal needs a consent that names the loss (G5 Lead; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G5 Lead; Supervisor, PO full authority 2026-11-24

- *Context:* "New AI Session in New Worktree…" makes a linked worktree per agent session. The brief asks for a sibling
  folder next to the repo, resolved at runtime, and a removal that never uses `--force` without a second confirmation
  naming what is lost. The repo may itself be a linked worktree, a bare repo or a submodule.
- *Decision:*
  - Location: `<parent of the main worktree>/<main worktree folder name>-worktrees/<branch slug>`, the slug being the
    branch name with `/` turned into `-`. From a linked worktree the folder sits next to the main worktree; for a bare
    repository the bare folder takes the main worktree's place. The sheet shows that real folder for a valid name and
    no folder for an invalid one.
  - Refused with a readable reason: not a repository, a submodule, an existing target path, an invalid name, a name
    that collides with a branch (case-insensitively, including `a` vs `a/b`) or a folder in the container.
  - Removal takes a `GitWorktreeRemovalConsent` (`.clean`, `.keepingUnmergedCommits`, `.discardingChanges`). The
    service runs git only when the consent equals the fresh check's `requiredConsent`; only `.discardingChanges`,
    given in the second dialog that names the files, adds `--force`. Main and locked worktrees are never removed.
    No branch is ever deleted.
- *Alternatives considered:*
  - Inside the repo (`.kite/worktrees/` or `.git/`-adjacent). Rejected: the folder would show in the file tree and in
    `git status` of the main worktree, and tools scanning the repo would see every agent's copy twice.
  - A Kite-owned folder in Application Support. Rejected: the user cannot find the worktree in Finder or the shell
    next to the repo, and the brief asks for a sibling.
  - A Bool `discardingChanges` on removal (G5-B first cut). Rejected in review: a clean tree with unmerged commits had
    to pass "discard changes", so the API did not say what the user agreed to.
- *Consequences:*
  - A submodule cannot get worktrees from Kite (its sibling folder would sit inside the superproject's tree).
  - A worktree that changed between the dialog and git (became dirty) is refused, not removed with force.
  - The `-worktrees` container stays after its last worktree is removed (Kite never deletes a folder it did not make
    in the same action).
