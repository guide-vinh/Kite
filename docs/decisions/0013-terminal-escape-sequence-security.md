# 0013 — Terminal security: OSC 52 and title reports
- **Status:** Accepted. Amended by [0031](0031-terminal-clipboard-links-titles-hardening.md)
- **Date:** 2026-10-29

## Context
- SwiftTerm v1.19.0 (pinned, see [0002](0002-swiftterm-pinned-by-commit.md)) handles OSC 52 in both directions in
  `Terminal.oscClipboard`:
  - writes call `clipboardCopy`;
  - reads (`52;c;?`) call `clipboardRead`, and the result is base64-encoded and **sent back to the process**.
- `LocalProcessTerminalView` implements both on `NSPasteboard.general` with no user action, so any program in the
  terminal could silently overwrite **and exfiltrate** the clipboard. Both methods are `public`, not `open`, so they
  cannot be overridden.
- Title reports are the CVE-2022-23465 / GHSA-jq43-q8mx-r7mq class (title-reporting escape → command injection),
  fixed upstream in 1.2.0.

## Decision
- **`TerminalDelegateProxy`** is installed as the view's `terminalDelegate` (assigned only in `setup()`; the session
  retains it because the property is weak). It forwards every other callback to the view, and:
  - **OSC 52 reads always return `nil`** (no API to enable them);
  - **OSC 52 writes go through `ClipboardWritePolicy`, `.deny` by default**; the provider uses `.deny`.
- **Title reports:** `windowCommand(.reportWindowTitle/.reportIconLabel)` returns `nil`; CSI 20t / 21t get SwiftTerm's
  fixed **empty** reply (`ESC ] L ESC \`, `ESC ] l ESC \`), so no title text is ever echoed. Accepted as a design
  choice instead of "no bytes at all".
- **Link clicks** (`requestOpenLink`) are forwarded unchanged; SwiftTerm opens them only on a user click.

## Alternatives considered
- **Override `clipboardCopy` / `clipboardRead` in a subclass** — not possible: the methods are `public`, not `open`.
- **Keep SwiftTerm's default clipboard behaviour** — rejected: silent clipboard overwrite and exfiltration.
- **Send no bytes at all for CSI 20t/21t** (brief's original requirement) — rejected: it needs filtering `send`,
  which keyboard and paste input share.
- **Allow OSC 52 writes by default** — rejected for Phase 1; a Settings opt-in may come later.

## Consequences
### Positive
- No program can read the clipboard through the terminal, and none can write it without an opt-in.
- Title text is never echoed back to the process.
### Negative
- Programs that copy through OSC 52 (for example from a remote shell) do not reach the clipboard.
- Link-click handling is only reviewed as far as "user action required".
### Follow-ups
- Possible Settings opt-in for OSC 52 writes.
- Step 8: review link clicks in the terminal (DECISIONS "Step 6", "Step 7c").

## Evidence
- Lead and Peer verified the SwiftTerm v1.19.0 source; the Supervisor read the proxy code (DECISIONS "Step 6").
- Tests (review `06-terminalkit.md`): write rejected with a spy writer; write allowed only with `.allow`; a read query
  sends 0 bytes; a positive control (DSR 6n) proves the spy sees responses; a secret title is set and the exact empty
  report contains no title bytes.
- TerminalKit 37 tests, 3 runs, no flakes.

## References
- [DECISIONS — Step 6 TerminalKit accepted](../DECISIONS.md#2026-10-29--step-6-terminalkit-accepted)
- [DECISIONS — SwiftTerm v1.19.0 pinned by commit (Known vulnerabilities)](../DECISIONS.md#2026-10-28--swiftterm-v1190-pinned-by-commit-464df5207fc2432e16c9a23abe538187196daf5f)
- Brief [`06-terminalkit.md`](../slp/briefs/06-terminalkit.md) (Security — OSC 52; Fix round 1),
  review [`06-terminalkit.md`](../slp/reviews/06-terminalkit.md), report [`06-terminalkit.md`](../slp/reports/06-terminalkit.md)
- Code: `Packages/TerminalKit/Sources/TerminalKit/TerminalDelegateProxy.swift`, `ClipboardWritePolicy.swift`
- Commits: `0e5da44` / `93bd139`
