# Step 31 merged: project quick switcher (⌃⌘P)
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged step 31 into main (ADR 0038).
  - ⌃⌘P "Switch Project…" in both presets, with no clash in WebStorm's macOS keymaps. IDEA-only actions and WebStorm's bundled-plugin shortcuts were not read.
  - Quick Open-family card: open projects most recently activated first with the current one last, then recents. Missing folders stay until the user removes them (⌘⌫ with an empty field, or the row's menu).
- **Repair of a shipped feature:** double-⇧ Search Everywhere and the quit question's window activator were broken in real windows. `ProjectWindowView` rebuilt its observer when the workspace arrived, so `hostsWindow` was false for every window. Fixed with `singleContent`. All 1551 tests had passed because every test faked that matcher; `ProjectWindowViewHostingTests` now hosts the real view.
- **Popup family:** one size budget (`PopupGeometry`) keeps cards inside the minimum window with a side margin; the esc cap shows once, in the field row; Recent Files gives the keyboard back.
- **Also fixed:** the empty editor fits the minimum window (drops hints, then sentence, then plate). Welcome's missing-folder name is `SecondaryLabel` at full opacity (it was 2.3–3.8:1).
- **Correction to the 2026-11-03 rail choices and rail spec §4:** JetBrains' Next / Previous Project Window are ⌥⌘` / ⌥⇧⌘`, not ⌘`. ⌘` stays the system's window cycling; step B must not inherit that note.
- **Safety incident:** a live-check script addressed the copy through a System Events name lookup, which brought the user's own Kite to the front and read its window title. The frontmost guard aborted before any input. `docs/slp/README.md` "Live checks" now requires a renamed executable.
- **Open:** live A–K ran on the build before the `singleContent` move, not the final build. ⌃⌘P and double-⇧ are on the user's live list. Renders were reviewed by the Lead (12 of 94 from r3), not by Fable.
- **Process (user, 2026-11-06):** no Fable for design or render review. Agents hand over through files, with short hand-backs.
- **Supervisor clean gate:** exit 0 on `ffd1b9c`. App 1566, TerminalKit 732, TerminalCore 572, GitKit 273, EditorKit 167, FileSystemKit 160, CoreKit 92, ProcessKit 74. 0 restarts.
