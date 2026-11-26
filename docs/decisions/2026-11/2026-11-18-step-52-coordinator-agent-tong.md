# Step 52: Coordinator ("Agent tổng") (PO plan stateful-beaming-tulip, Lead decisions)
- **Date:** 2026-11-18
- **Author:** PO plan stateful-beaming-tulip, Lead decisions

- **Agent tổng is an ordinary Claude Code session that Kite starts in a terminal tab.** There is no SDK, no API key
  and no new dependency, and Kite makes no network call. Cross-session messages (`ListAgents`/`SendMessage`) are Claude
  Code's own. Hub step A (Hub repo `docs/REPORT-A.md`) proved the round trip between local sessions.
- **Typed lines.** Coordinator: `claude --name agent-tong --add-dir <project>…`, one `--add-dir` per project on the rail
  at launch, the hub itself left out. `--add-dir` lets agent tổng Read each `docs/slp/STATUS.md` without a permission
  prompt (REPORT-A finding 3). New AI Session with Claude Code: `claude --name <project folder name>`, so agent tổng
  finds each Supervisor by the session names in `projects.md`. There is a Settings switch, on by default. Codex and
  Custom are never named.
- **Folder names reach the typed line now.** This is an exception to brief 40 "Safety". It stays safe because each
  word goes through `ShellWord`: a word of safe ASCII characters is typed as is; any other word is single-quoted, with
  `'\''` for each `'`, which reads the same in zsh, bash and fish. A name loses its control characters and leading `-`.
  A path with a control character is skipped.
- **Name rule for a second tab:** `Name-2`, `Name-3`… (the lowest number no live tab of the same workspace has).
  The names are not persisted. Two projects whose folders have the same name get the same name; the hub skill then
  tells them apart by `[ref]`/cwd.
- **The coordinator flow never touches the user's agent choice.** It opens a tab through the same steps as New AI
  Session: hold the command, check the tool, then type (`runAISession`). A live tab tagged `agent-tong` in the hub
  workspace is selected instead of opening a new one.
- **Shortcut ⌃⌥⌘A, the same in both presets.** Tests show it is free in both presets and not reserved.
- **First use:** the folder picker; then, for a folder without `CLAUDE.md`, a confirm dialog and a create-only write
  of the hub template. The template is the Hub repo's files, shipped in `App/Resources/HubTemplate`, with a generic
  `projects.md`.
- **Hub `.claude/settings.json` denies Bash.** It lives in the Hub repo and the template, not in Kite's or the user's
  settings. Reason: shell calls with operators stopped agent tổng at a permission prompt (REPORT-A finding 3), and it
  only needs Read and the messaging tools.
- **Settings → General:** the "AI Session" and "AI agents" groups are merged into one "AI agents" / "Agent AI" group.
