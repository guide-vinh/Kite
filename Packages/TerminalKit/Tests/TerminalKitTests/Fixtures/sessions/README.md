# Session recordings

Output-only recordings in Kite's own `.termrec` format (version 1; see `Recording/TermRecordingEncoder.swift`),
made by `SessionRecorder` on our own PTY spawn with a clean temp `HOME`, `TERM=xterm-256color`, `LANG=en_US.UTF-8`,
programs from the system default path only, and scrubbed of user, host and path strings. Each recording has a
`<name>.sequences.txt` golden (sorted sequence inventory) checked by `SessionReplayTests`.

| File | Program and version line | Size | Recorded | Script |
|---|---|---|---|---|
| `vim.termrec` | vim — `VIM - Vi IMproved 9.1 (2024 Jan 02, compiled Aug  8 2026 16:52:02)` | 24x80 → 30x100 | 2026-11-05 | `vim -u minimal.vimrc -N -i NONE -n notes.txt`: insert a line, visual-line select, `:split`, resize, `:qa!` |
| `less.termrec` | less — `less 668 (POSIX regular expressions)` | 24x80 → 30x100 | 2026-11-05 | `less long.txt` (200 lines): space, `b`, `/marker`, `G`, resize, `q` |
| `git-log-p.termrec` | git — `git version 2.54.0 (Apple Git-157)` | 24x80 | 2026-11-05 | `git log -p` of 4 generated commits through the default pager: space, `q` |
| `git-diff.termrec` | git — `git version 2.54.0 (Apple Git-157)` | 24x80 | 2026-11-05 | `git diff` of changes to 4 generated files through the default pager: space, `q` |

`minimal.vimrc` is the committed vimrc of the vim script (copied into the temp directory before the run).

Not recorded (the programs are not on the system default path of the recording machine; their tests skip with
"`<program>` is not installed on the system path; recording skipped"):
- `htop` — script: `htop -d 10`, F1, `q`, `q`.
- `fzf` — script: fixed input list via `FZF_DEFAULT_COMMAND`, type `bet`, Enter.

## Re-record

```sh
KITE_RECORD_SESSION=<name> swift test --package-path Packages/TerminalKit --filter SessionRecording
# <name>: vim, less, git-log-p, git-diff, htop, fzf, or all
KITE_UPDATE_SNAPSHOTS=1 swift test --package-path Packages/TerminalKit --filter SessionReplay
```

Then review the new `.sequences.txt` diff, update this table (version line, date) and grep the decoded output for
user names, paths and e-mail addresses before committing.
