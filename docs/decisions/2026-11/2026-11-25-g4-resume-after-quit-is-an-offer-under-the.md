# G4: Resume after quit is an offer under the restored tab, typed only on a click (G4 Peer, PO full authority 2026-11-24)
- **Date:** 2026-11-25
- **Author:** G4 Peer, PO full authority 2026-11-24

- *Context:* ADE roadmap G4. A tab that ran Claude Code or Codex comes back as a plain shell after a relaunch. The brief
  asks for a Resume action typing `claude --resume <id>` / `codex resume <id>`, and a "Resume AI Session…" command
  typing the bare picker. The id must come only from the files Kite already reads (FR-TERM-89), never from message
  text, and nothing may start on its own.
- *Decision:*
  - Each tab keeps the agent running in it (`TerminalTab.runningAgent`): the kind from the probe rounds, the id from
    the facts. The tab record (version 4) stores `agentKind` (a name, so an unknown kind decodes and offers nothing) and
    `agentSessionID`. When the agent ends, the record forgets it, so only a tab that still ran an agent at quit offers
    Resume.
  - The id is typed only when it has a UUID's form (both tools use one) and then through `ShellWord`; anything else,
    or no id, types the tool's picker. ProcessKit already keeps only ids of ASCII letters, numerals and `-`.
  - The offer is a slim bar under the restored tab's terminal in the exit bar's look, with Resume and "×". It never
    takes the keyboard. It goes on Resume, on "×", or when an agent is seen in the tab; an offer not taken is offered
    again at the next launch.
  - Resume and the command share the coordinator's typing path (`typeAgentLine`, moved out of `+Coordinator`): the
    shell must be idle, the tool found in the login shell, then the line is typed. A busy shell shows a notice
    ("Resume types its command at the shell prompt…"). The resumed session takes a fresh G2 baseline.
  - The command is File → Resume AI Session… (⌃⌥⌘T, both presets), right after New AI Session. It types the picker
    for the agent the selected tab's offer names, else the last-used agent; Custom counts as Claude Code.
- *Alternatives considered:*
  - Resume automatically at launch. Rejected by the brief: an agent must never start without the user.
  - Read the id at quit time straight from the tool's files. Rejected: the brief allows only the facts Kite already
    reads, and quit must stay fast. Amended (Supervisor review): while the facts are not wanted (menu bar icon off,
    no board), the probe round reads an agent tab's id alone (`AgentSessionFactsReading.sessionID`: pid file or the
    rollout's first line), only until it is known, never for a tab without an agent.
  - A banner at the top of the panel, like New AI Session's notice. Rejected: the offer belongs to one tab; a panel
    banner would name the wrong tab once the user switches.
  - Keep the offer after the agent ran and ended in the restored tab. Rejected: that session was resumed or replaced.
  - ⌃⌥⌘U for the command. Rejected for ⌃⌥⌘T, next to New AI Session's ⇧⌘T in the agent key family.
- *Consequences:*
  - An older build reading a version 4 record does not restore the tabs (its readable versions stop at 3), as with
    every earlier version bump.
  - A live check (quit and relaunch with real Claude Code and Codex tabs) is still needed: FR-TERM-94 stays Partially.
