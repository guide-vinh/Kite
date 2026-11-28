# The login-shell base environment carries launchd's `SSH_AUTH_SOCK`
- **Date:** 2026-11-27
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by Peer sshsock

- **Context:** PO report: every terminal inside Kite asks for the SSH key passphrase; Terminal.app does not. The
  clean base of 52ace635 ([0007, amendment 2026-10-29](../0007-login-shell-environment.md#amendment-2026-10-29--clean-base-environment))
  starts the login-shell capture from an allowlist and reads only `__CF_USER_TEXT_ENCODING` from Kite's inherited
  environment. launchd gives every GUI app `SSH_AUTH_SOCK`, the socket of the macOS ssh-agent; the base dropped it,
  so neither the captured environment nor anything built from it had an agent. The terminal
  (`TerminalEnvironmentBuilder`, used by `KiteTerminalSession` and `SwiftTermSession`) and git (`GitEnvironment`)
  both take their variables only from that captured environment, so both lost it. Before the fix,
  `LoginShellSessionVariableTests` failed 5 of 7 expectations.
- **Decision:**
  - `LoginShellBaseEnvironmentKey.agentSocket` (`SSH_AUTH_SOCK`) joins the allowlist, and
    `LoginShellBaseEnvironmentKey.inherited` (`__CF_USER_TEXT_ENCODING`, `SSH_AUTH_SOCK`) names every key
    `LoginShellBaseEnvironment.make` copies from the inherited environment, when present and not empty.
  - Only `SSH_AUTH_SOCK` is added: `launchctl print gui/<uid>` shows it as the only entry of the GUI session's
    `environment`. The other launchd-provided variables either are already derived (`HOME`, `USER`, `LOGNAME`,
    `SHELL`, `TMPDIR`, `PATH`), already copied (`__CF_USER_TEXT_ENCODING`), or describe Kite's own launchd job
    rather than the session (`XPC_SERVICE_NAME`, `XPC_FLAGS`), so passing them would mislabel the user's shells.
  - The variable seeds the shell; the user's startup files keep the last word. An rc that exports its own socket
    or unsets it wins in the capture; ssh's own `IdentityAgent` (for example a password manager's agent) is read
    from the ssh config by ssh itself and is untouched.
  - Only the path string passes through. Kite never opens the socket, never reads `~/.ssh`, the keychain or a key,
    and never logs the value (the fallback warning still logs only the shell path and reason).
  - Git: `GitEnvironment.variables` copies every captured variable, so git calls now get the socket too.
    GitKit runs no fetch or push today; the socket matters for ssh commit signing (`gpg.format=ssh`) and hooks
    that use ssh. `GIT_TERMINAL_PROMPT=0` stays.
- **Alternatives considered:**
  - Pass Kite's whole inherited environment again: rejected, it re-opens the leak 0007's amendment closed
    (`CLAUDE_CODE_CHILD_SESSION` and other launcher variables).
  - Ask launchd at runtime (`launchctl getenv SSH_AUTH_SOCK`): rejected, an extra process at startup for a value
    the app already inherits from the same launchd session.
  - Inject the socket only in the terminal: rejected, git calls would still lack it, and the rc files could not
    override it during capture.
- **Consequences:** terminals and git calls reach the macOS ssh-agent as Terminal.app shells do. Tests:
  `LoginShellSessionVariableTests` (base, echo shell, rc sets, rc unsets, fallback),
  `LoginShellSessionVariableRealShellTests` (real zsh and bash with a temp `HOME`: pass-through and rc wins),
  `GitCommandInvocationTests.environmentIsInheritedSanitizedAndForced` (git keeps the socket). If a future launchd
  session variable appears, it is added to `LoginShellBaseEnvironmentKey.inherited` with its own reason.
