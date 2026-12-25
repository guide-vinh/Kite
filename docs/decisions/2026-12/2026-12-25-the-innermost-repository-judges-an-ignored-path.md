# The innermost repository judges whether a path is ignored
- **Date:** 2026-12-25
- **Author:** Supervisor (PO full authority 2026-11-24), brief FIX0120 / GIT128; recorded by Peer GIT

- **Context:** `CLIIgnoreChecker` sent every path of a folder to `git check-ignore` at the opened repository's root.
  git exits 128 for the whole batch when one path is inside a submodule, so opening a submodule in the Files tree
  showed "Git command failed (exit code 128)." and its folder unfiltered.
- **Decision:** `IgnoreCheckScope` splits the paths by reading the file system before git runs. A path inside a nested
  repository (submodule, linked worktree, clone) is judged from that repository's root, by its rules only. A path
  behind a symlinked folder of the repository is never ignored, also when the link leads to a folder of the same
  repository. A path of a submodule without a repository is never ignored: after an exit 128 the index
  (`git ls-files --stage`) names the submodules, their paths are left out and the rest is asked once more. A refusal
  that no submodule explains is reported as before. Paths go to git precomposed (NFC).
- **Alternatives considered:** reading git's message (forbidden, CLAUDE.md §5); one process per path (slow); reading
  the index before every check (a second process for each folder of every repository).
- **Consequences:** a nested repository that the outer one ignores as a whole shows its own files by its own rules once
  opened. A folder reached through a link inside the repository shows files the target's rules would hide.
