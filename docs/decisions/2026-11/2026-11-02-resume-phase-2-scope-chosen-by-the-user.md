# Resume: Phase 2 scope chosen by the user
- **Date:** 2026-11-02
- **Author:** User (per the title)

- **Decision (user):** build the four ideas taken from OpenIDEA (Apache 2.0 — ideas only, no code copied):
  1. Search Everywhere: one field for files, actions/commands and settings, opened by double-⇧ like IntelliJ.
  2. JetBrains-style keymap.
  3. Tool windows toggled with number shortcuts.
  4. A public benchmark in the README.
- **Decision (user):** shortcuts should map like JetBrains.
- **Decision (user):** the Kite UI is still not good-looking enough, so the design gets another round.
- **Supervisor choices:**
  - Keymap presets "JetBrains (macOS)" (the new default) and "Kite classic" (current shortcuts), chosen in Settings → Keymap. All shortcuts still come from `ShortcutRegistry`.
  - Under JetBrains, editor line actions that JetBrains users expect — toggle comment (⌘/), duplicate line (⌘D), delete line (⌘⌫ in the editor), move line (⌥⇧↑/↓) — are added.
  - The design round produces critique and directions first, as offscreen renders and HTML mockups (pen.dev quota). The user picks before any code.
