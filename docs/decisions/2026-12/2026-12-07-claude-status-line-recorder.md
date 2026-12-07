# Claude Code sessions Kite starts record the account's usage through their status line
- **Date:** 2026-12-07
- **Author:** Lead "usage", on the PO's choice of option A (2026-12-07); brief by the Supervisor.

- **Context:** The menu bar shows how much of the 5-hour and weekly limits is used. Claude Code gives these numbers to a
  status line command only (code.claude.com/docs/en/statusline.md: `rate_limits.five_hour` / `.seven_day`). Kite makes no
  network call and reads no credentials (CLAUDE.md §6). Many users, the PO among them, have a status line of their own:
  it must look and behave exactly as before.
- **Decision:**
  - **Launch.** New AI Session, the coordinator and Resume type `claude --settings <file> …`. The file sets `statusLine`
    only: the user's own object with its command replaced, its other fields (`padding`, `refreshInterval`, …) as written.
    The Custom command, Codex and a `claude` typed by hand are left alone.
  - **Pass-through.** The command is shell text: the shell replaces itself (`exec`) by the recorder, which stores the two
    windows and replaces itself by the same shell running the user's command, with the same input on a socket pair
    whose buffer holds all of it. One pid throughout, so output, exit status and Claude Code's cancel reach the user's
    command as before. `__CF_USER_TEXT_ENCODING`, which CoreFoundation adds to the recorder, is put back.
  - **Whose status line.** Found again at each run, so `/statusline` and an edited file work in a running session:
    project local (at the repository's or main checkout's root), shared project, user (`CLAUDE_CONFIG_DIR`, else
    `~/.claude`). Only the `statusLine` key is decoded. None configured: no output. Files that cannot be read: the command
    found at launch.
  - **In doubt, as before.** The plain line is typed when the menu bar icon is off, a settings file cannot be read or has
    a `statusLine` in an unknown form, `claude --version` is below 2.1.211 (the version whose place for
    `settings.local.json` Kite follows) or gives no answer in 3 s, the shell's alias or function for `claude` has its own
    `--setting…` option or names another `claude` by path, the shell is not zsh, bash or fish, or the recorder does not
    run on this Mac.
  - **Where the recorder lives.** `Kite.app/Contents/Helpers/kite-statusline` (target KiteStatusLine, code in
    `Packages/ProcessKit/Sources/ClaudeStatusLine`), not copied out: an update replaces it with the app, and new sessions
    get the path the app has then. A session that runs while the app moves or goes finds nothing at the old path, and its
    shell text runs the user's command itself.
  - **The settings file** is in `Application Support/<bundle id>/StatusLine/`, named by a hash of its content, mode 0600.
    It is never changed or deleted: a running session may read it again. The line typed shows its full path (about 100
    characters), so a line repeated from the shell's history works in any terminal; an environment variable would not.
  - **Records.** `StatusLine/usage/<pid of claude>.json`: per window the percentage, the reset time and when that value
    was first seen. One file per process and a rename per write, so sessions never overwrite each other and no lock can
    delay a status line. A value that did not change keeps its time (an idle session's `refreshInterval` must not make an
    old value the newest); the newest change of any session wins. Files older than 8 days are deleted.
  - **Age.** The app, not the recorder, finds how old the shown value is: the later of its first time and the last API
    response (an assistant entry with a usage, no error) in the transcript of a session that reports that same value.
    The record's pid leads to the session through the reader of the session files (ADR 2026-11-21
    menu-bar-reads-ai-session-files-read-only), only when that process already ran when the record was written. A
    response never decides which value is shown: a long one is written down after another session's newer report.
    No match: the first time, as recorded. The record has no new field, and the status line does no more work.
  - **Codex.** The session files' reader (ADR 2026-11-21 menu-bar-reads-ai-session-files-read-only) also decodes
    `rate_limits` of `token_count` events: `limit_id`, and per window `used_percent`, `window_minutes`, `resets_at`. Windows
    are told apart by their length; only the account's own limit (`codex`, or no id) counts; the newest report wins.
- **Alternatives considered:**
  - A pipe in front of the user's command (`recorder | command`): a cancel ends the shell and leaves the command running;
    measured, the control run fails.
  - Only the command found at launch: `/statusline` would do nothing in a session Kite started.
  - Writing the recorder into `~/.claude/settings.json`: changes the user's files and every session outside Kite.
  - The usage endpoint with the user's token: a network call and a credential.
  - A repeated report counts as new: an idle session's timer would keep an old value current, and put it before a newer one.
  - A copy of the recorder in Application Support: outlives the app and can be older than it.
- **Consequences:**
  - Kite reads one more key of the user's and the project's Claude Code settings, and runs `claude --version` and the
    login shell once per app run before the first session.
  - Each status line run takes about 6 ms longer (measured: 4.5 ms to 10.2 ms, median of 60).
  - A changed `padding`, `refreshInterval` or `hideVimModeIndicator` applies from the next session; the command at once.
  - With no status line configured, Claude Code still counts one as set: its documentation says it then hides some footer
    hints, such as `? for shortcuts`.
  - `/cd` to another project inside a session: the folder Claude Code reports as the project decides.
  - The real Claude Code CLI was not run with this; one check with it stays open before a release.
