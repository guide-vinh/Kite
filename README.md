# Kite

[![Latest release](https://img.shields.io/github/v/release/guide-vinh/Kite?label=latest)](https://github.com/guide-vinh/Kite/releases/latest)
![macOS 14+](https://img.shields.io/badge/macOS-14%2B-blue)
[![License: MIT](https://img.shields.io/badge/license-MIT-green)](LICENSE)

Kite is a small, native macOS app for working with AI agents in the terminal. Run Claude Code and Codex sessions
side by side, see which one needs you, review what each one changed, and commit it, all in one window.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/hero-dark.png">
  <img alt="A Kite project window: the changes in the sidebar, a diff of one file, and three agent sessions in the terminal below" src="docs/images/hero-light.png">
</picture>

## What Kite does

**The terminal comes first.** Every project window has a fast terminal with tabs that behave like your own login
shell. **New AI Session** (⇧⌘T) starts Claude Code, Codex or a command of your own in a new tab. Each agent tab
shows its own mark, a ring while it works, and a bell when it needs you. Maximize the terminal when the agent is
all you want to see.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/agents-terminal-dark.png">
  <img alt="The terminal maximized: an agent asks before it runs a command; the other tabs show a Codex session that needs you and a Claude Code session at work" src="docs/images/agents-terminal-light.png">
</picture>

**Read a session as a chat.** **Toggle Chat** (⌃⌘C) shows a Claude Code tab's conversation beside its terminal:
your prompts, the agent's answers with code blocks, each tool call, and the images in the conversation, inline.
Chat follows the session as it works; you keep typing in the terminal.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/chat-dark.png">
  <img alt="A Claude Code session with its Chat beside the terminal: the tool calls, the image the agent read and a code block" src="docs/images/chat-light.png">
</picture>

**Terminals in the editor area.** **Move Terminal Tab to Editor Area** (⌃⌘T) puts a terminal tab in the editor's
tab strip, next to the diff you are reviewing; ⌃⌘T again moves it back to the panel.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/editor-terminal-dark.png">
  <img alt="An agent's terminal as a tab in the editor area beside a diff tab, showing its test run, with two more agent tabs in the panel below" src="docs/images/editor-terminal-light.png">
</picture>

**Every session on one board.** **AI Sessions** (⌃⌥⌘S) lists the agent tabs of all open projects: working, needs
you, idle or error, the model, how much of the context window is used, and the branch. Press ↩ to jump to a
session, ⌘↩ to review its changes. **Next Session That Needs You** (⌃⌥⌘N) takes you straight to the next one waiting.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/sessions-board-dark.png">
  <img alt="The AI Sessions board with seven sessions in three projects, two of them near the context limit" src="docs/images/sessions-board-light.png">
</picture>

**Review what the agent changed.** Kite remembers where each AI session started, so **Review Session Changes**
(⌃⌥⌘R) shows only that session's work, not your own edits mixed in. Stage, unstage, read the diff unified or
split, and commit from the Changes panel. Discarding changes always asks first.

**See the images an agent makes.** When an agent prints the path of a screenshot, click it (or press ⌥⌘I for the
last one) and it opens in a viewer beside the terminal.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/image-viewer-dark.png">
  <img alt="The image viewer beside the terminal, showing the second of three screenshots an agent printed" src="docs/images/image-viewer-light.png">
</picture>

**Keep an eye on agents from the menu bar.** The menu bar icon lists every agent session by project, with the
ones that need you first. Click one to go to its tab.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/menu-bar-dark.png">
  <img alt="Kite in the menu bar: five agent sessions in two projects, with New AI Session and Open Kite below" src="docs/images/menu-bar-light.png" width="420">
</picture>

**More for agent work:**

- **Resume after quit.** A restored tab that ran an agent offers to resume that session.
- **One worktree per session.** **New AI Session in New Worktree** (⌃⇧⌘T) gives an agent its own git worktree, so
  parallel agents on one repository don't step on each other.
- **One Coordinator for every project.** The Coordinator (⌃⌥⌘A) is one Claude Code session, an orchestrator for
  your multi-agent work: you tell it the job, it hands tasks to each project's session, follows them and gathers the
  results. **Send to Coordinator** (⌃⌥⌘H) hands a finished task back to it.
- **Shift-Return makes a new line** in both Claude Code and Codex.
- **Jump between turns.** ⌥⌘↑ and ⌥⌘↓ move through a long transcript one agent turn at a time.
- **Many projects, one app.** The project rail keeps your open projects at hand, each with its own app icon or
  its initials; ⌃⌘P switches between them.

![The Coordinator hands tasks to each project's Supervisor; Supervisors report back](docs/images/coordinator-flow.png)

Kite also has a file tree and a light editor, kept for reading and quick fixes. Kite speaks English and
Vietnamese.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/images/settings-shell-dark.png">
  <img alt="Kite's Shell settings" src="docs/images/settings-shell-light.png" width="680">
</picture>

## Download

Get **Kite-x.y.z.dmg** from the [latest release](https://github.com/guide-vinh/Kite/releases/latest), or
**Kite-x.y.z-macOS.zip** (not the Source code archives).

Requirements: macOS 14 Sonoma or later.

## Install

1. Open **Kite-x.y.z.dmg** and drag **Kite** onto the **Applications** folder next to it.
2. Open Kite. The app is signed with a Developer ID and notarized by Apple, so it opens without a security warning.

With the zip instead: double-click **Kite-x.y.z-macOS.zip** to unzip it, then drag **Kite.app** into your
**Applications** folder.

## Updates

Kite updates itself through [Sparkle](https://sparkle-project.org):

- **Kite → Check for Updates…** checks right away.
- Automatic checks can be turned on or off in **Settings → General**.
- Every update is checked against Kite's signing key before it installs.

The feed Kite reads is the `appcast.xml` attached to the
[latest release](https://github.com/guide-vinh/Kite/releases/latest) of this repository. The release script attaches
it to every release; please do not edit it by hand: a wrong entry breaks updates for everyone.

## Privacy

Kite sends no telemetry and makes no network calls of its own. The only exception is the update check: it reads
`appcast.xml` from this repository's latest release and downloads the update zip when you install one. Agents run
as your own command-line tools; Kite only reads their local session files to show their state.

## Build from source

Requirements: macOS 14 or later, Xcode 27.2, and [XcodeGen](https://github.com/yonaskolb/XcodeGen) (the Xcode
project is generated from `project.yml`). [SwiftFormat](https://github.com/nicklockwood/SwiftFormat) is needed for
`make lint` only.

```sh
make generate build   # generate Kite.xcodeproj, then a Debug build (warnings are errors)
make run              # build and launch it
make test             # every package's tests and the app's tests
```

Debug builds have no updater (the feed is empty there). `make release-build` builds a Release
`build/release/Kite.app` that reads the same update feed, signed ad hoc on your Mac (no Developer ID, no
notarization). Measured performance targets are in [docs/performance.md](docs/performance.md).

## Contributing

Read [CLAUDE.md](CLAUDE.md) first: it holds the project's rules (architecture, no hardcoding, git safety, testing)
and the Definition of Done that every change must meet. Decisions are recorded one file each under
[docs/decisions/](docs/decisions/). Kite deliberately stays small: no LSP, refactoring, debugger, plugin system or
indexing.

## License

Kite is released under the [MIT License](LICENSE). It includes third-party code under its own licenses, listed in
[THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md).
