# Step 50: AI agent fidelity (Supervisor decisions on plan 50 §7.5)
- **Date:** 2026-11-15
- **Author:** Supervisor decisions on plan 50 §7.5

- **Terminal identity.** Tabs get `TERM_PROGRAM=Kite` and `TERM_PROGRAM_VERSION` from `Bundle.main`; inherited
  terminal variables (`TERM_PROGRAM*`, `LC_TERMINAL*`, `ITERM_*`, `KITTY_*`, `WEZTERM_*` and similar) are stripped.
  Reason: Claude Code and Codex choose notification channels and key setups from these; Kite must never be taken for
  iTerm2 or kitty.
- **Progress.** OSC 9;4 drives Kite's own "working" mark on both engines; SwiftTerm's built-in progress bar is not
  shown. Reason: one look on both engines, one agent-state model for tabs, notifications and step 51.
- **Image paste.** With the foreground process `claude` or `codex`, ⌘V with only an image on the pasteboard sends ⌃V
  so the agent attaches the image; elsewhere a short hint. Settings switch, on by default.
- **Scrollback default.** 50,000 lines only if a measurement shows under about 50 MB extra per tab with a long Claude
  transcript on both engines; otherwise 20,000. Numbers recorded in the step 50 report.
- **New AI Session.** The sparkle is one click for the last-used agent; a chevron or right-click opens Claude Code,
  Codex, Custom; Settings sets the default.
