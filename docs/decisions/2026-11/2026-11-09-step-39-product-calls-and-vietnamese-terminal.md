# Step 39: product calls and Vietnamese terminal, merged at `e7873be`
- **Date:** 2026-11-09
- **Author:** Not recorded.

- **PO decision, 2026-11-09:** the Supervisor settles open decisions with the Lead without the PO; the PO only cares about the final output. Pushing, deploying and relaxing a test criterion still go to the user.
- **Supervisor decision:** editor tab minimum raised from the user's 130 pt to 155 pt, tail cut, so tabs that differ late in the name stay distinguishable. At Medium a selected `Sample8.swift` still reads `Sample8.sw…`; 157 would leave one tab at Small.
- **Lead decisions:** ⌘W needs the key project window and no card, and keeps the keyboard focus where it was, so typed text cannot land in a file. A context row counts once per column in split find. Bell interval 1 s per tab. A Vietnamese language sets `LC_CTYPE=UTF-8` and no `LANG`, because macOS has no `vi` locale (`locale -a`: 0). `Jane Example`, `alice` and `bob` stay as fake identities.
- **Bug fixed on the way:** SwiftTerm really beeped on each BEL; the bell is now visual only in both engines.
- **`git puâh` is not fixed:** 48 modelled sequences per engine did not reproduce it. Real input-method typing has not been tested.
- **Render check:** two runs, 1761 of 1763 identical, 0 partly drawn frames. Off the expected list, not relabelled: `ts-settings-keymap-large-dark` and `ts-sheet-settings-keymap` differ in run 1 only, at the search placeholder's text rendering (cause unknown); 12 unified `find-*` renders are 1728 px high against the reference's 1718. The Supervisor measured the main display's visible height at 862 pt (1724 px), one of the three heights seen for these renders, so the height follows the screen's visible area (test harness, not product). Whether Dock or display changes caused each value was not measured.
- **Not run:** real input-method typing, VoiceOver speech, bell motion, ⌘W with a real key window, a render on another day. Old names remain in `.pen` files and design PNGs (`.pen` was out of scope).
- **Supervisor clean gate on main `e7873be`:** exit 0. App 2197, TerminalKit 773, TerminalCore 572, GitKit 305, EditorKit 248, FileSystemKit 164, CoreKit 99, ProcessKit 80. 0 restarts. Evidence `build/evidence/39/` (ignored); render reference for the next step is `build/evidence/39/reference-r39-run1`. Report `docs/slp/reports/39-product-calls.md`.
