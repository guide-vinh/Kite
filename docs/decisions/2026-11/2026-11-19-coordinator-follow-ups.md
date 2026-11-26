# Coordinator follow-ups (HUB-C, step 52 known limits; Peer design choices)
- **Date:** 2026-11-19
- **Author:** HUB-C, step 52 known limits; Peer design choices

- **Two open projects whose folders share a name get `<folder>@<parent>` session names** ("Kite@work",
  "Kite@me"), with more ancestors (`Kite@src@a`) while the parents match too; a folder whose name no other open
  project has keeps its plain name. Both projects of a pair get the suffix, so the names differ whichever opened first.
  Pure: `ClaudeSessionName.base(project:among:)`, over the rail's projects at each New AI Session. Reason: `@` needs
  no quoting in any shell, reads as "Kite at work", and cannot be mistaken for the `-2` numbering.
- **The Claude Code session name is part of the remembered terminal tab** (`TerminalTabRecord.claudeSessionName`,
  record version 3; versions 1 and 2 still restore, without names). A restored hub tab is the coordinator's again and
  Supervisor numbering goes on. The restored tab is still a fresh shell: nothing runs until the user asks.
- **Coordinator types its line again in its tab when that tab's shell is idle** (its `claude` quit, or a restored
  tab), checked by the foreground probe Kite already has, right before typing. Nothing is typed while another program
  runs there, or while the tab's own start may still be on its way: from an AI session's start until the probe first
  sees an agent in the tab (`TerminalTab.isAwaitingAgent`). Reason: never type into another program; a second press
  right after the first must not type the line twice.
- **A stored hub folder that fails to open is kept** (the error is shown). Reason: a volume that is not mounted is
  often away only for now; Settings → General changes or clears the folder. A folder that turns out to be a project
  is still forgotten.
