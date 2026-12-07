# HANDBACK: account usage in the menu bar (Lead, 2026-12-07)

Branch `usage`, from main 571bed8f. Matrix: `MATRIX.md`. The gate on the final tip is in the reply.
**The real Claude Code CLI was not run with this feature. That check stays open before a release.**

## What changed
- Icon: 5-hour percentage (option A). Near the weekly limit: "Week 92%"; near both: "91% · Week 96%". Settings switch.
- Panel: usage per tool on top; "Reset 1:00 PM" and a dash once a window is over.
- `claude` lines Kite types carry `--settings <file>`; the recorder `Contents/Helpers/kite-statusline` stores the two
  windows and becomes the user's own status line. Codex usage comes from its rollouts.
- Brief item 5: the ring clears the Codex mark (smaller glyph, bigger ring), the Idle chip shows in light mode,
  "Context nearly full" / "Ngữ cảnh sắp đầy". The sessions board shares these views and changes too.
- Found by the hosted run and fixed, both older than this branch: the panel ran off the right edge of the screen on
  macOS 27; a second click on the icon closed and reopened the panel.
- ADRs: `2026-12-07-claude-status-line-recorder.md`, `2026-12-07-account-usage-display-rules.md`. Spec FR-TERM-105, 106.

## Ran
- Matrix: 58 cells = 51 PASS, 5 pruned, 2 not run. Controls: listed there, each failed as it should.
- Hosted, rows read from each results.txt: 47793663871 = 0 PASS, 3 FAIL (the two panel bugs, and a check that did not
  allow for a wrapped line). 47796946371, after the fixes = 3 PASS, 0 FAIL.
- Full `make test` before the last fixes: one failure, the count of search keywords (105, now 106); fixed, and its suite
  passes. The full run after that is the gate.
- Release build: the helper is in the app, universal, hardened runtime; the deep signature check passes.
- Cost per status line run: 4.5 ms without, 10.2 ms with the recorder (median of 60, Release helper).

## Inferred
- That Claude Code reads `--settings`, runs the command with `sh` and cancels by a signal: from its documentation.
- That it does not read a `--settings` file again for `padding` or `refreshInterval`: not documented, from memory.
- Developer ID signing takes the helper: `scripts/developer-id.sh` lists `Helpers`; not run.

## Not run
- The real CLI. To check: a status line of one's own looks the same, the percentage appears after the first answer,
  `/statusline` changes the line, and how the footer looks with no status line configured.
- A menu bar so full that macOS hides the item.

## Deviations
- One run of a new test called the real `claude --version` once: its fixture had no stub and fell through to this Mac's
  PATH. HOME was a temp folder. The fixture now has only the stub and system folders on PATH and refuses anything else.
- To learn the format, I read the `rate_limits` objects (only those) of recent Codex rollouts on this Mac.

## Visible defects and limits
- The typed line is long (about 100 characters of path) and wraps in a narrow terminal.
- With no status line configured, Claude Code's documentation says it hides some hints such as "? for shortcuts".
- "~" can show beside a current value when Kite cannot find the session's files, or while only subagents work for 30
  minutes. (Branch `usagefix` fixed the two defects listed here before: "~" while a session works, the cut focus ring.)
- With macOS keyboard navigation, each session row in the panel takes two Tab presses (older than this branch).
- A `claude` alias or function that names a path, or has its own `--settings`, gets the plain line: no Claude data.

## Decisions for the Supervisor
1. The week beside the icon (in place of a 5-hour number that is not near its limit): show the PO the render.
2. Users with no status line: record and lose the footer hint (as built, per the brief), or leave them alone.
3. "Near" at 80 %: for the week this can show for days.

Renders (local, not committed): `docs/slp/handoff/work/usage/renders/` in the main checkout.
