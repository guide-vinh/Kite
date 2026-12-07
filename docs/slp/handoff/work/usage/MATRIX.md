# USAGE matrix (Lead, 2026-12-07)

A cell is `PASS <evidence>`, `P<n>` (pruned, reason below) or `N` (not run).
H1, H2, H3: hosted run 47796946371, real pointer, step files `scripts/live-check/audit3/steps/usage/h1..h3`.
U: unit tests. H4: hosted run 47804730375 (branch `usagefix`), `h4-focus-ring`, Tab; h1 to h3 pass there too.
R: renders (`MenuBarUsageSnapshotTests`, viewed: en light, vi dark, en/vi panels). PK: ProcessKit tests.

## Thinking (BRIEF-CHECKLIST)
- Containers: the status item (now as wide as its picture) and the menu bar panel (a section on top, so it is taller). No
  view in a project window moves. The session row mark and chip are also the sessions board's.
- State: `menuBar.showsUsage` is kept across relaunch. Usage records are files, kept 8 days. The panel open or closed: no.
- Interactions: New AI Session, coordinator, Resume, update resume (the typed line); the icon's attention state; the
  menu bar switch; `/statusline` and edited settings while a session runs.

## Display states
| State | Item, EN and VI, light and dark | Panel | Live |
|---|---|---|---|
| No data | PASS U R | PASS R | PASS H1 |
| One tool | PASS U R | PASS R | PASS H1 |
| Two tools | PASS U | PASS R | P1 |
| Near the 5-hour limit | PASS U R | PASS R | PASS H1 |
| Near the weekly limit | PASS U R | PASS R | PASS H1 |
| Near both | PASS U R | PASS R | P2 |
| Old value | PASS U R | PASS R | P3 |
| Working session, same percentage for over 30 minutes: no "~" | PASS PK U | PASS PK U | P3 |
| Idle session on its refresh timer: "~" | PASS PK U | PASS PK U | P3 |
| Reset passed | PASS U | PASS R | PASS H1 |
| Only one window | PASS U | PASS R | P1 |
| Attention and near limit | PASS U R | PASS R | PASS H1 |
| Switch off | PASS U | PASS H2 | PASS H2 |

## Contexts
| Context | Result |
|---|---|
| Quit and relaunch (value and switch) | PASS H2 |
| Update relaunch, session resumes with the recorder | PASS H3 |
| App path changes; recorder gone while a session runs | PASS PK |
| Second window | PASS H2 |
| Several sessions, newest wins | PASS H2, PK (12 sessions, 2 writers each) |
| An idle or slower session's old value never replaces a newer one | PASS PK |
| Session ended, `/clear`, pid used again: the age stays, or falls back to the first time | PASS PK |
| Full screen | PASS H2 (the label; the menu bar itself is hidden there) |
| Dark and Vietnamese | PASS H2 R |
| VoiceOver label | PASS U H1 H2 |
| Narrow menu bar (width: 24, 66, 104 pt live; at most 130) | PASS U H1 |
| A menu bar too full for the item | N: needs a Mac with many items; macOS then hides the item |
| Real click opens; second click, Esc close; panel on the screen | PASS H1 H2 H3 |
| Keyboard navigation: a whole focus ring on every item (light: no session, one session; dark VI: no session) | PASS H4 |
| ↑↓ in a list that scrolls: a whole ring on every row, light and dark | PASS R |
| Split, Tabs, split editor | P4 |

## Status line pass-through (PK, same bytes and exit status with and without the recorder)
| Case | Result |
|---|---|
| Slow, failing, no output, killed by a signal, missing command | PASS |
| Multi-line, ANSI, links, not UTF-8 | PASS |
| Spaces and quotes in the path, here-document, syntax error | PASS |
| Environment, folder, `$0`, umask, 1 MB input | PASS |
| Cancel reaches the user's command (same pid) | PASS |
| Local over shared over user; worktree; `CLAUDE_CONFIG_DIR` | PASS |
| Command changed, removed or half written during a session | PASS |
| `padding`, `refreshInterval` and unknown fields kept | PASS |
| Records folder gone or read-only; input Kite cannot read | PASS |
| Plain line: old or no claude, own `--settings` alias, broken settings, icon off | PASS |
| New AI Session, coordinator, Resume record; Custom and Codex do not | PASS U |
| Live with a stub: the user's two lines show | PASS H1 |
| The real Claude Code CLI | N: not allowed in this task; open before release |

## Controls (the fix taken out, the check must fail)
| Taken out | Failed |
|---|---|
| `exec` (recorder in front of the command) | cancel, environment, same bytes |
| `__CF_USER_TEXT_ENCODING` put back | same bytes (`env`) |
| An unchanged value keeps its time | idle timer, newest wins |
| Settings read at each run | change during a session, precedence, worktree |
| Socket buffer sized to the input | 1 MB input |
| Second click closes the panel | hosted 47793663871: 3 of 3 step files FAIL |
| The last API response counts (the age) | working session, same value in two sessions, session ended |
| A timer run or a repeated report is not new | idle timer, old value never replaces a newer one |
| Only an API response counts, not any transcript entry | idle timer |
| A response never picks the value | old value never replaces a newer one |
| The process ran when the record was written | pid used again |
| Codex: the last report's own time | unchanged value |
| The panel's own focus ring | rows and footer item, light and dark; hosted 47804742640: h4 FAIL, top and bottom sides only |
| The focused row scrolls clear of the fades | rows, light and dark |
| Rename instead of writing in place | an open reader keeps the whole old record (the concurrent test alone did not show it) |
| Panel size | a probe gives 0 x 0 with the old option; hosted 47793663871 shows the panel cut off |

Pruned: P1 no second tool's stub reports usage live; same code as one tool. P2 the item's width and text are in U and R.
P3 needs 30 minutes of waiting; the clock is injected in U. P4 the menu bar is outside the project windows, and every
layout types the line through the same code.

Counts: 68 cells = 59 PASS, 7 pruned, 2 not run.
