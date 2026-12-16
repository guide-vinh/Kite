# A resumed Claude session gets back --remote-control and --add-dir, read from the process's own arguments
- **Date:** 2026-12-16
- **Author:** Supervisor brief RCRESUME (PO-reported defect); recorded by the RCRESUME Peer

- **Context:** After an update relaunch every resumed Claude tab ran `claude --settings … --resume <id>` without the
  `--remote-control [name]` and `--add-dir` it was started with, so the Hub could no longer message those sessions.
  `AgentResumeLine` typed only the id; `TerminalTabRecord` kept only the kind and the id (brief RCRESUME, FR-TERM-108).
- **Decision:** Kite reads the options from the running `claude` process's own `argv` (`sysctl KERN_PROCARGS2`, no
  shell-out): `ProcessKit.SysctlAgentLaunchOptionsReader` (shared `ProcessArgumentsSysctl`: current user and start time
  checked, buffer wiped) → `ProcessArgumentsParser` → `CoreKit.ClaudeLaunchArguments`, which keeps only
  `--remote-control [name]` and `--add-dir <directories...>` read as Claude Code's own parser reads them (optional name:
  the next word unless it starts with `-`; variadic folders up to the next option; `--opt=value`; `--` ends options;
  relative folders against the tab's folder). It is read once per agent process in the probe rounds
  (`TerminalTabsViewModel+AgentFacts`, `TerminalTab.launchOptionsProcess`), kept in `TerminalAgentResume.launch` and in
  three optional record fields (`agentRemoteControl`, `agentRemoteControlName`, `agentAdditionalDirectories`, within
  version 4; older records decode with none). `AgentResumeLine.line(for:sessionID:launch:)` appends them, every value
  through `ShellWord`, only for Claude resumed by a valid id; `TerminalTabsViewModel.resumeLine(of:)` first drops folders
  that are gone (logged as a count only). Codex lines and the picker are unchanged.
- **Alternatives considered:** (1) The line Kite itself typed (`AISessionCommand` / `startAISession`): misses every
  session the user started by hand in a tab, which is how the PO starts Remote Control sessions. (2) Claude Code's
  session files: the pid file records the session id and cwd, not the launch options. (3) A Settings toggle "Always
  enable Remote Control when resuming": the fallback the brief named; not needed since the process arguments are
  reliable for what Kite must restore, and a toggle cannot restore the RC name or the folders.
- **Consequences:** Remote Control turned on inside a session (a slash command) is not in `argv` and is not restored;
  `--remote-control-session-name-prefix` and `--name` are not carried (out of the brief). A session already resumed
  without the options before this fix cannot get them back. Arguments of a platform binary or another user's process
  are not read. A relative `--add-dir` is read against the tab's shell folder at read time, not the process's own cwd.
