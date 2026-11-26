# Kite Sky applied and merged
- **Date:** 2026-10-29
- **Author:** Not recorded.

- **Decision:** Kite Sky (round 4 direction B) merged to main; ADR 0016 Accepted. Supervisor clean rebuild: 574 tests pass (CoreKit 39, ProcessKit 69, GitKit 79, FileSystemKit 35, TerminalKit 40, App 312), lint clean.
- **Contrast (light / dark):** UI text 4.52 / 4.54; non-text 3.37 / 4.15; unfocused selection vs sidebar 1.69 / 1.78; terminal fg 14.31 / 14.52; lowest ANSI 7.02 / 7.05; dim default 3.07 / 4.51 (light uses the approved ≥ 3.0 exception; dim ANSI slots measured, not asserted, per that exception).
- **Test changes accepted:** Get Info wide minimum 600 → 560 (spec caps the card at 560); light-dim headroom check replaced by the approved ≥ 3.0 check.
- **Known deviations:** status capsules on the right; no chevron on highlighted recent row; no folder glyph on Open Folder…; regular-weight "Merge in progress"; dark hero greyer; extra tab-strip separator; `✻`/`⎿` font fallback. Live key-window checks still pending with the user.
