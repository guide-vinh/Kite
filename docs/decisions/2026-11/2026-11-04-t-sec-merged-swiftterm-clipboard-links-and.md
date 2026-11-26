# T-sec merged: SwiftTerm clipboard, links and titles hardened
- **Date:** 2026-11-04
- **Author:** Not recorded.

- OSC 52 writes blocked (no opt-in for SwiftTerm; the own terminal gets the opt-in), OSC 52 reads answer nothing, links open only on ⌘-click and only `http`/`https` (all `file:` links blocked: some file types run code), titles stripped of control/bidi characters and capped at 256. ADR: `docs/decisions/0032-terminal-clipboard-links-titles-hardening.md` (renumbered from 0031 at merge; 0031 is the own-terminal ADR, 0030 is reserved for step 25).
- Not live-checked: whether `currentEvent` is the ⌘ mouse-up when SwiftTerm asks to open a link (fails safe: links would not open).
