# Session recordings

Output-only recordings in Kite's own `.termrec` format (version 1; see `Recording/TermRecordingEncoder.swift`),
made by `SessionRecorder` on our own PTY spawn with a clean temp `HOME`, `TERM=xterm-256color`, `LANG=en_US.UTF-8`,
the system default path as the child's `PATH`, and scrubbed of user, host and path strings. vim, less and git are
looked up on the system default path. htop and fzf are not part of the system: they are looked up on the recording
machine's login-shell PATH (`$SHELL -l -i`, resolved at runtime, no directory named; `ProgramLookup`, Supervisor
decision 2026-11-20), and the found program's path and directory are scrubbed too. Replay needs no program. Each
recording has a `<name>.sequences.txt` golden (sorted sequence inventory) checked by `SessionReplayTests`.

| File | Program and version line | Size | Recorded | Script |
|---|---|---|---|---|
| `vim.termrec` | vim — `VIM - Vi IMproved 9.1 (2024 Jan 02, compiled Aug  8 2026 16:52:02)` | 24x80 → 30x100 | 2026-11-05 | `vim -u minimal.vimrc -N -i NONE -n notes.txt`: insert a line, visual-line select, `:split`, resize, `:qa!` |
| `less.termrec` | less — `less 668 (POSIX regular expressions)` | 24x80 → 30x100 | 2026-11-05 | `less long.txt` (200 lines): space, `b`, `/marker`, `G`, resize, `q` |
| `git-log-p.termrec` | git — `git version 2.54.0 (Apple Git-157)` | 24x80 | 2026-11-05 | `git log -p` of 4 generated commits through the default pager: space, `q` |
| `git-diff.termrec` | git — `git version 2.54.0 (Apple Git-157)` | 24x80 | 2026-11-05 | `git diff` of changes to 4 generated files through the default pager: space, `q` |

`minimal.vimrc` is the committed vimrc of the vim script (copied into the temp directory before the run).

Not recorded yet: htop and fzf were not installed on the recording machine's login-shell PATH on 2026-11-20 (KX-01;
nothing is installed for a recording). Their tests skip with "`<program>` is not installed on the login-shell PATH;
recording skipped":
- `htop` — script: `htop -d 10 -p 1` (only `launchd` is listed: no process or command line of the recording
  machine's user), F1, `q`, `q`.
- `fzf` — script: fixed input list via `FZF_DEFAULT_COMMAND`, type `bet`, Enter.

Once one is recorded, the replay suites pick it up from this directory; declare its facts in
`SessionFixtureFact.expected` and its ignored-sequence count in `ScreenReplayTests.expectedIgnoredCounts` (both
fail without an entry), review the goldens, and add it to the table above.

## Re-record

```sh
KITE_RECORD_SESSION=<name> swift test --package-path Packages/TerminalKit --filter SessionRecording
# <name>: vim, less, git-log-p, git-diff, htop, fzf, or all (htop and fzf run the login shell to find the program)
KITE_UPDATE_SNAPSHOTS=1 swift test --package-path Packages/TerminalKit --filter SessionReplay
```

Then review the new `.sequences.txt` diff, update this table (version line, date) and grep the decoded output for
user names, paths and e-mail addresses before committing.
