# The find bars' state is not remembered across a relaunch
- **Date:** 2026-12-05
- **Author:** Supervisor, PO full authority 2026-11-24; recorded by the STATEFIX Peer

- **Context:** The CROSSMODE state inventory (`docs/slp/reports/2026-12-05-crossmode.md`) lists the terminal find bar
  and the editor's find (`TerminalFindController.swift:13-14`) as forgotten with no stated reason. The UI brief
  checklist asks a yes or no, with an ADR for no, for every UI state.
- **Decision:** Not saved, by design: a find bar (open or closed, its query, its options, its current match) is a
  transient tool for the content on screen now, and the content it matched (a terminal's live output, an edited
  buffer) is not the same after a relaunch.
- **Alternatives considered:** Remembering the last query per terminal or editor tab: rejected, a reopened bar with an
  old query and stale match counts over new output misleads more than it saves typing.
- **Consequences:** After a relaunch every find bar is closed and empty. Nothing to migrate.
