# Step 27 Floating Glass round 3 merged
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged round 3 polish into main:
  - scope chip on AccentSoft;
  - Settings chip state;
  - `Layout.findPopupWidth` 840, capped at window − 160;
  - find bar on the level-3 card (Kite engine);
  - Claude sparkle on the terminal pill;
  - Recents branch line;
  - tree status letters;
  - Settings switch focus ring as a whole capsule.
- **Supervisor clean gate:** exit 0.

  | Package | Tests |
  |---|---|
  | CoreKit | 86 |
  | ProcessKit | 72 |
  | GitKit | 150 |
  | FileSystemKit | 160 |
  | TerminalKit | 539 |
  | TerminalCore | 503 |
  | EditorKit | 167 |
  | App | 1410 |

- **Perf (Lead, 3 runs before and after):** within noise; 120 Hz held.
- **Accepted gaps:**
  - SwiftTerm's find bar is not restyled until T20. Restyling it would drop regex, whole-word and the match count.
  - No focus ring on editor tab chips or terminal pills: they do not take keyboard focus.
  - Untracked files show "U", consistent with the Changes list.
- **CoreKit:** `TerminalTheme.findBar` is additive and optional.
- **Not verified live:** vibrancy, shadows and hover (no Screen Recording).
