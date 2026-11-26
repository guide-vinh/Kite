# POL2: Codex pill mark, Run rows answer the accessibility press (Peer, PO full authority 2026-11-24)
- **Date:** 2026-11-24
- **Author:** Peer, PO full authority 2026-11-24

- **The terminal pill shows each agent's own mark.**
  - *Context:* POL1 gave Codex rows in the menu bar their own glyph, but the terminal pill still drew Claude Code's
    sparkle for every agent (`TerminalPillMark.claude` stood for any agent).
  - *Decision:* `TerminalPillMark.agent(TerminalAgentKind)` replaces `.claude`. One source for both places:
    `TerminalAgentKind.markSymbol` (`SymbolName.claudeSparkle`, `SymbolName.codexMark`, renamed from
    `menuBarCodex`) and `Palette.agentMark` (`ClaudeBadge` for Claude Code, `SecondaryLabel` for Codex). The pill
    draws the agent glyph in a frame of the measured width (`TerminalPillMeasure.agentMarkWidth`): SwiftUI lays the
    code glyph out up to 1 pt wider than its symbol image, and the pill measure must cover the drawn pill.
  - *Alternatives considered:* a `.codex` case beside `.claude`. Rejected: a third agent would need a third case and
    a third copy of the symbol choice. A Custom agent mark. Rejected: a Custom command is no agent Kite knows (no
    process rule finds it), so its pill keeps the running dot, which is already its own mark and borrows nothing.
  - *Consequences:* Codex pills are a few points wider than Claude Code pills (the code glyph is wider). Claude
    Code pills can change by at most 1 pt (the frame is the symbol image's rounded width).
- **The project rail shows the running agent's own mark** (Supervisor's follow-up, same defect class).
  - *Context:* the rail drew the Claude sparkle for a project whose only agent was Codex: the tile's disc, the
    expanded row's glyph and the hover hint's line (their labels already said Codex).
  - *Decision:* all three take `TerminalAgentKind.markSymbol` and `Palette.agentMark` for the project's agent. The
    tile's Codex disc is `SecondaryLabel` with the code glyph in the shell colour (`Palette.agentBadgeGlyph`, reads
    as cut out in light and dark; decorative like the white sparkle), fitted into a 9 pt box
    (`Layout.projectRailAgentGlyphBox`); the disc is held to 3:1 on every rail surface (new contrast pair). The hint's
    agent glyph is fitted into its 13 pt box, as the expanded row draws it. With Claude Code and Codex both running,
    the project's agent stays Claude Code (`ProjectTerminalStatus`'s existing rule, the same as a tab's
    `TerminalAgentKind.detect`), so the sparkle shows and the hint says "Claude running".
  - *Alternatives considered:* both marks side by side when both run. Rejected: the tile has one agent slot, the
    row's glyph strip would grow, and the hint's line would need a new combined string; one agent per project keeps
    one rule everywhere. Codex's disc in `ClaudeBadge` orange. Rejected: orange is Claude Code's colour.
  - *Consequences:* a Codex-only project reads as Codex everywhere in the rail and the switcher (which draws the
    row's glyphs); a mixed project reads as Claude Code, as before.
- **Run rows answer the accessibility press as a click does.**
  - *Context:* the LC2 harness found that Problems rows had no press action, so VoiceOver users could not open a
    problem. Task rows had only the named Run action.
  - *Decision:* a problem row's default accessibility action opens it (`RunPanelViewModel.open`, the click's route).
    A task row's selects it, as a click does. Running stays the named "Run" action and Return, so a VO-Space never
    starts a task by surprise. Labels are unchanged.
  - *Alternatives considered:* the task row's press runs the task (as Return and a double click do). Rejected: a
    click does not run it, and running is a side effect the user should ask for by name.
  - *Consequences:* SwiftUI now reports both rows with the button role. The hosted test
    `RunPanelAccessibilityPressTests` presses the real AX elements; it fails without the change.

## 2026-11-24: Kite is an ADE, terminal and agents first (Supervisor, PO full authority 2026-11-24)

- *Context:* PO direction, 2026-11-24: focus mainly on the terminal and support it well as an ADE, because from now on Kite is mostly for agents, and viewing code the traditional way will go away. Kite was already terminal first (11-11, 11-15). This statement goes further: agents running in the terminal become the main user, and reading code the traditional way fades.
- *Decision:* Kite's product goal becomes an Agent Development Environment.
  - Work is ranked by how well it serves agent sessions in the terminal:
    - running many sessions;
    - knowing which one needs the user;
    - reviewing what an agent changed (diff, git);
    - context and cost;
    - handing work between sessions (agent tổng).
  - The editor stays as a review and quick-fix surface. New editor authoring features (LSP-like help, refactors, rich editing) are dropped from the roadmap. Editor fixes are done only when a defect blocks review.
  - A roadmap, `docs/slp/plans/ADE-roadmap.md`, lists the gaps and the order.
- *Alternatives considered:*
  - Keep the IDE roadmap with terminal priority. Rejected: it spends effort on code authoring that the PO says will not be used.
  - Remove the editor. Rejected: a quick read and edit of a file an agent touched is still needed for review.
- *Consequences:*
  - `docs/slp/ROADMAP-ide.md` editor steps (45, 48) are parked.
  - New features are judged against Claude Code and Codex sessions first.
  - TEMB (embeddable terminal) fits this direction and continues.

## 2026-11-24: ADE roadmap order approved (Supervisor, PO full authority 2026-11-24)

- *Context:* `docs/slp/plans/ADE-roadmap.md` lists the gaps G1–G10 for the ADE direction.
- *Decision:* Build in this order:
  1. G1, the engine flip.
  2. G2, "what this session changed".
  3. G3, the sessions overview with a "next session that needs you" key.
  4. G4, resume after quit.
  5. G5, one worktree per agent session.

  G6, G8, G9 and G10 are fill-ins. G7 waits for G1. G1 starts after LC2, and the default flips only when LC2's terminal rows pass on `.kite`. At most two tracks run at once, TEMB being one of them. The `01-product.md` wording lands with G1.
- *Alternatives considered:*
  - G3 first, because it is the most visible. Rejected: G2 gives the board its "Review" action, and G1 halves the cost of the later engine work.
  - G5 early. Rejected: it writes to repos, and its value shows only through G2 and G3.
- *Consequences:* the parked and dropped editor steps are listed in the roadmap §3.
