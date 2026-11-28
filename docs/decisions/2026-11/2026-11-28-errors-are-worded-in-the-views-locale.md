# Errors stay typed until the view words them in its own locale
- **Date:** 2026-11-28
- **Author:** Peer (errloc brief), PO full authority 2026-11-24; recorded by the Peer

- **Context:** RV-REL3 found Vietnamese views showing English error text: view models turned typed errors into
  Strings with `localizedDescription` / `errorDescription`, which use the process's language, not the view's
  `\.locale` (renders and previews run an English process). Commits 296f0ee5 and 76ad2cb7 fixed three CoreKit errors
  by hand; every other error path had the same defect.
- **Decision:** CoreKit has `LocaleMessageError` (a `LocalizedError` with `message(locale:)`), `ErrorMessage.text(_:locale:)`
  for any error (Foundation's text for system errors) and `LanguageBundle.bundle(for:in:)` (a module's `.lproj` for a
  locale). Every CoreKit error, `TerminalPanelError` (TerminalUI) and every App error type conforms; `errorDescription`
  stays the process-language message for logs and tests. View models, banners, cards and states keep the typed error
  (`WorkspaceErrorReporter.error`, `GitStepFailure`, `CommitFailureText`, `DiffLoadFailure`, `SessionChangesState`,
  `BranchSwitchPhase`, ...) and the view resolves it with its `\.locale`. `scripts/check-error-locale.sh` (run by
  `make test` through `test-error-locale`, with a self-test) fails on `.localizedDescription` / `.errorDescription`
  in App or TerminalUI outside a declaration, a log line, a comment or a line under `// process-language: <reason>`.
- **Alternatives considered:** resolving with `Locale.current` at display time (still the process's language in
  renders); a Swift Testing source scan (the shell script runs before the slow app build and has a sabotage self-test);
  flagging stored `String` properties named `*Error` / `*Message` (misses computed paths, flags plain texts).
- **Consequences:** a new error shown in the UI conforms to `LocaleMessageError`; a deliberate process-language read
  (a system `NSError`'s text, a tests-only accessor) carries a `// process-language:` note. Texts written into the
  terminal's own screen (`KiteTerminalSession.spawnFailed`) and Foundation's system error texts stay in the process's
  language: no view locale reaches them.
