# Login-shell capture starts from a clean base environment
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Bug:** the capture ran with Kite's inherited process environment, so variables of the launching process
  (e.g. `CLAUDE_CODE_CHILD_SESSION`) leaked into every terminal and git call, and the fallback returned them too.
- **Decision:** the login shell starts from an allowlist only (`HOME`, `USER`, `LOGNAME`, `SHELL`, `TMPDIR`, `LANG`,
  `PATH` = `confstr(_CS_PATH)`, inherited `__CF_USER_TEXT_ENCODING`); every fallback returns the same clean base.
  The old provider init keeps compiling; its dictionary now means "inherited environment".
- **Consequence:** the fallback `PATH` is the system default only.
- ADR: [0007 amendment](../0007-login-shell-environment.md#amendment-2026-10-29--clean-base-environment)
