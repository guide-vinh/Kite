# The Changes panel's attach is keyed on the panel, not on the resolved git services
- **Date:** 2026-12-10
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by Peer GITSTATUS2

- **Context:** Brief GITSTATUSHANG: hosted run 48370252916 attempt 2 left IW.hunk's Changes list on "Reading git
  status…" for good. `WorkspaceViewModel.connectGit` skipped the attach when `gitServices` was already set. The services
  are resolved lazily by several callers (`resolveGitServices`): the Quick Open index started in the same task group, a
  restored diff tab and an AI tab's session baseline. When one of them won the race, `connectGit` only called
  `requestRefresh()`, which does nothing before `GitPanelViewModel.attach`, so no status read ever started.
- **Decision:** `connectGit` (App/ViewModels/Window/Workspace/WorkspaceViewModel+Git.swift) returns early only when the
  panel is attached (`git.isAttached`), checks it again after the await, and then attaches every version control panel.
  The Debug trace (`GitPanelTrace`, `GitCommandTrace`) logs whether another caller resolved the services first. Test:
  `WorkspaceViewModelTests.gitPanelIsAttachedWhenAnotherCallerResolvedTheServicesFirst`. Spec FR-GIT-10 acceptance (3).
- **Alternatives considered:** a timeout and retry around the first status read (the brief's fallback): rejected, the
  git commands did not hang (hosted run 48454563898's git trace: every command ended, the longest after 3.6 s on the cold
  first launch); the panel never asked for a read. Making every
  other caller attach the panel: rejected, it spreads the panel wiring over several call sites.
- **Consequences:** whichever caller resolves the services first, the panel is attached once the environment is ready.
  A later `connectGit` (a restarted run) still only refreshes.
