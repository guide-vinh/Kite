# Step 49: terminal depth (decisions taken during the step; merge entry follows the gate)
- **Date:** 2026-11-12
- **Author:** Not recorded.

- **Shell integration (zsh only).** A `ZDOTDIR` wrapper in `Application Support/<bundle id>/ShellIntegration/zsh`
  sources the user's own files; after startup the user's `ZDOTDIR` (or its absence) is back, no `KITE_*` variable is
  left, `HISTFILE`, history options and prompt are untouched (hosted real-zsh tests compare with a plain session in six
  startup cases). Marks: OSC 133 A/C/D for row marks, plus OSC 633 A/C/D/E; the tracker reads 633 only. Reason:
  SwiftTerm (pinned, unpatched) keeps its own 133 parser and exposes neither exit code nor command text. Accepted
  side effect on SwiftTerm: a prompt always starts on a new line (zsh's `%` end-of-line mark no longer shows).
- **Signed marks.** OSC 633 C, D and E carry a per-session nonce (unset from the environment before any user file
  runs); unsigned 633 C/D/E are ignored, and a D only counts after the session's own C. Reason: a program that prints
  marks (a `cat` of a log, a remote shell with its own integration) must not add commands, finish a running one or
  paint failure bars. Limit: a same-user process can still read the nonce from the shell's initial environment.
- **Keys.** ⌘↑/⌘↓ (previous/next prompt) and ⌘K (Clear Terminal) in a new `.terminal` shortcut context, enabled
  whenever a terminal has focus (even without marks), so they never reach the running program; ⇧⌘H Command History
  is global; ⌃R stays the shell's.
- **Storage.** Command history: one JSON file per project (SHA-256 of the path) under Application Support, not
  UserDefaults (unbounded user data, one folder to delete); turning it off stops recording and keeps what is saved
  (Supervisor). Scrollback restore: plain text only, so no escape sequence can be replayed; the save time is kept in a
  header; off stops saving and deletes nothing.
- **Restore race (N10).** A tab the user opens while a restore is being checked wins (FR-TERM-18); the project's old
  record, and its saved output, go away with it.
- **Render harness.** `SnapshotRenderer` hides terminal views during the window pass and draws their own captures,
  because SwiftTerm drew outside its bounds with scrollback (ghost rows). The 52 `max-*`/`read-*` renders stayed
  pixel-identical to `reference-v1-run1`.
