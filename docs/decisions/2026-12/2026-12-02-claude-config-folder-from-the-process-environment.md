# Kite reads one variable, CLAUDE_CONFIG_DIR, from a Claude Code process's environment
- **Date:** 2026-12-02
- **Author:** Supervisor decision 2026-12-02; recorded by Lead CHATVIEW

- **Context:** Kite finds a Claude Code tab's session files through `<config>/sessions/<pid>.json` (FR-TERM-89). The
  config folder came only from Kite's own login-shell environment (`AgentConfigDirectories`), so a
  `CLAUDE_CONFIG_DIR` set for one tab (an `export` in that tab, a direnv `.envrc`, a wrapper script or alias) was
  missed: no facts in the menu bar and no Chat view (design `docs/slp/plans/chatview/design.md` §2). ADR 2026-11-21
  (menu bar reads AI session files, read-only) lists "env" under "Never read", and `AgentProcessIdentity` says Kite
  reads a process's pid and start time, "never its arguments". The Supervisor decided on 2026-12-02 (PO open question 3)
  that Kite may read this one variable from the process.
- **Decision:**
  - ProcessKit's `SysctlProcessEnvironmentReader` reads `sysctl([CTL_KERN, KERN_PROCARGS2, pid])` of the tab's Claude
    Code process only, only when the process belongs to the current user and started when its `AgentProcessIdentity`
    says (`proc_pidinfo`; a reused pid is not read). The pure `ProcessArgumentsEnvironmentParser` extracts exactly the
    key `CLAUDE_CONFIG_DIR`, only from the environment section (an argument that reads `CLAUDE_CONFIG_DIR=…` never
    matches), and only an absolute UTF-8 value. The buffer is wiped (`memset_s`) and dropped right after; no other
    argument, variable or value is kept, returned or logged. Failures answer `nil` and log a failure name and errno only,
    never the value. The value is read once per process (pid + start) and cached.
  - `ClaudeSessionLocator` (ProcessKit, behind CoreKit's `ClaudeSessionLocating`) tries the candidate config folders in
    order, each once: the Settings override (`AppSettings.claudeConfigFolderOverride`, default none), the process's own
    `CLAUDE_CONFIG_DIR`, Kite's login-shell value, `~/.claude`. The first folder whose `sessions/<pid>.json` matches the
    process start wins; the pid record is the proof, so probing several folders cannot pick another process's session.
    The record is read again on each call (`/clear`, `/resume` switch the session id). Results: located, transcript
    missing (the Chat view's "file removed" state), or not found with the folders looked in.
  - `AgentSessionFactsReader` uses the same locator for Claude Code (its content-free decoder and guard test are
    unchanged); Codex is unchanged.
  - This changes ADR 2026-11-21's "Never read: … env" and the "never its arguments" rule for this one key only;
    everything else there still holds. Under tests and renders the composition root uses `NoClaudeSessionLocator`;
    tests read only a child process they start with an invented environment.
- **Alternatives considered:** (a) only Kite's login-shell value plus the Settings override: misses per-tab values, the
  common case for people who keep several config folders; (b) read the tab shell's environment: not reliably knowable
  (the variable may be set by a wrapper or `.envrc` after the shell started); (c) scan every config folder Kite can find:
  guesses, and could show another session; (d) keep the whole environment for other uses: reads far more than needed,
  rejected.
- **Consequences:** a per-tab `CLAUDE_CONFIG_DIR` works for the menu bar facts and the Chat view. macOS hides the
  environment of platform (Apple-shipped) binaries from `KERN_PROCARGS2`; Claude Code is not one. A future macOS could
  restrict it further: the step then finds nothing and the chain falls through to the login-shell value, `~/.claude` and
  the Settings override (set from the Chat view's empty state, P4).
