# Every launch of the live-check copy uses the fixture shell, proven to reach only the agent stubs
- **Date:** 2026-12-04
- **Author:** Peer (AUDIT3 fixes), under the Supervisor's brief; recorded by the Peer

- **Context:** AUDIT3 run 7: File > New AI Session in New Worktree… → Create started the real Claude Code CLI in the
  KiteAgentCheck copy (the network guard killed it after about 6 s). The copy was launched with the person's own
  environment, so Kite captured the person's login shell (`$SHELL -l -i`, their `.zshrc` puts `/opt/homebrew/bin`
  first) and the new worktree's AI tab typed a bare `claude` that resolved to the real tool. The stubs were on PATH
  only in tabs where a check had typed the export line first; New AI Session, the sparkle, Resume, the worktree sheet
  and the coordinator all bypassed them. The copy's AI command setting was not involved (Claude Code's command is
  fixed, `AISessionCommand.defaultCommand`).
- **Decision:** `CopyLauncher.launch` always sets `SHELL` to the fixture shell (`UpdateRelaunchFixture`, written with
  the stubs by `FixtureShellWriter`: only the stubs' bin folder and the system folders on PATH, none of the person's
  startup files); a check may not set `SHELL`, `ZDOTDIR` or `KITE_USER_ZDOTDIR` itself (`CopyShellGuard`). Before every
  launch `CopyShellProbe` runs that shell as the copy will (interactive and not) and refuses the launch (an abort)
  unless `command -v claude` and `command -v codex` are exactly the stubs. Tests: `CopyShellGuardTests`.
- **Alternatives considered:** prepending the stubs to PATH in the launch environment: the person's `.zshrc` prepends
  its own folders again. Sourcing the person's files, then prepending the stubs: a precmd hook or a function named
  `claude` in them could still win. Setting the copy's custom AI command to the stub: Claude Code and Codex items ignore
  it.
- **Consequences:** the copy's tabs no longer see the person's tools (nvm, brew); a check that needs one must name it
  by a system path or add it to the fixture shell on purpose. The AR.relaunch / UW.wait checks keep passing the same
  `SHELL`.
