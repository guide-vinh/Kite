# 0032 — Terminal hardening: no OSC 52 clipboard, ⌘-click http(s) links, sanitized titles
- **Status:** Accepted (pending Supervisor review). Amends [0013](0013-terminal-escape-sequence-security.md).
- **Date:** 2026-11-04

## Context
- DECISIONS 2026-11-04: Kite will replace SwiftTerm with its own terminal; its security defaults are "OSC 52
  clipboard write off, links open only on ⌘-click, titles sanitized". This step applies them to the SwiftTerm terminal
  now, through SwiftTerm's public delegate API only (pin `464df52` unchanged, no patch).
- Before this step ([0013](0013-terminal-escape-sequence-security.md)):
  - OSC 52 writes had an `.allow` path (`ClipboardWritePolicy`, `ClipboardWriting`, `SystemClipboardWriter`), unused
    outside TerminalKit;
  - `TerminalDelegateProxy.requestOpenLink` forwarded to the view, whose default opens **any** scheme with
    `NSWorkspace.shared.open` (`TerminalView.openDefaultLink`), including `file:` URLs and bare existing paths;
  - OSC 0 / 2 titles reached the tab unchanged (control characters, bidi overrides, any length).
- SwiftTerm (pinned source, `Mac/MacTerminalView.swift` `mouseUp`) calls `requestOpenLink` only from `mouseUp`, when
  `linkForClick(at:hasCommandModifier:)` returns a match. With the default `linkHighlightMode = .hoverWithModifier`
  that already needs ⌘, but under `.always` / `.hover` an explicit (OSC 8) link matches on a plain click, so the ⌘ rule
  must be enforced in Kite.

## Decision
- **OSC 52 writes are a no-op.** `TerminalDelegateProxy.clipboardCopy` only logs one debug line ("Blocked an OSC 52
  clipboard write", no content, no length). `ClipboardWritePolicy`, `ClipboardWriting`, `SystemClipboardWriter` and the
  matching `SwiftTermSession` init parameters are removed. OSC 52 reads still return `nil` (SwiftTerm then sends
  nothing back).
- **Links:** `requestOpenLink` is never forwarded to the view. The pure `TerminalLinkPolicy` decides:
  `.open(URL)` only when the click is a ⌘-click, the scheme is `http` / `https` (case-insensitive), the URL has a
  non-empty host, the link is at most `TerminalKitLimits.maxLinkLength` (2048) **UTF-8 bytes** and has no whitespace
  or control/format characters. Otherwise `.ignore(TerminalLinkIgnoreReason)`, logged without the URL.
  - ⌘-click = `NSApplication.shared.currentEvent` (injected provider) is `.leftMouseUp` with `.command` in its
    modifier flags. A plain click, a programmatic call or no current mouse-up event never opens anything.
  - Allowed links go to the injected `TerminalLinkOpening` (`WorkspaceLinkOpener` → `NSWorkspace` in production).
  - **`file:` links (and bare paths) are blocked entirely.** Opening a local file launches its default handler;
    besides apps and executables, `.terminal`, `.command`, `.webloc` / `.inetloc` / `.fileloc`, `.pkg`,
    `.mobileconfig`, `.prefPane` can run code or install things, so no safe allowlist can be proven here.
- **Titles:** `TerminalTitleSanitizer` (pure) removes every scalar of general category Control (C0, DEL, C1) and the
  bidi controls U+061C, U+200E, U+200F, U+202A–U+202E, U+2066–U+2069, then caps the title at
  `TerminalKitLimits.maxTitleLength` (256) characters (grapheme clusters, never split). The proxy sanitizes before
  both `onTitleChange` and forwarding; a title that sanitizes to empty is dropped (the tab keeps its title).

## Alternatives considered
- **Keep the OSC 52 `.allow` path unused** — rejected: the charter says "make it a no-op"; dead opt-in code is a
  future foot-gun.
- **Allow `file:` links with an extension allowlist** — rejected: see above; the charter allows "block `file`
  entirely and report it".
- **Rely on SwiftTerm's `linkHighlightMode` for the ⌘ rule** — rejected: other modes accept plain clicks on explicit
  links, and the mode is a view property anyone could change.
- **Patch SwiftTerm** — rejected: out of scope (pin unchanged, own terminal planned).

## Consequences
### Positive
- No program in the terminal can read or write the system clipboard.
- A program can no longer make a click open `file:`, `x-apple…`, app-scheme or `javascript:` links, or open anything
  without ⌘.
- Titles cannot carry escape/bidi tricks or unbounded length into the tab strip.
### Negative
- Programs that copy through OSC 52 (tmux, vim, remote shells) never reach the clipboard; there is no opt-in.
- ⌘-clicking a file path or `file:` link in the terminal does nothing (previously it opened the file).
- A link that `URLComponents` cannot parse is ignored (`.malformed`), even if a browser would accept it.
### Follow-ups
- Kite's own terminal (DECISIONS 2026-11-04) should keep these defaults and reuse the two pure types.

## Evidence
- Tests: `TerminalLinkPolicyTests`, `TerminalTitleSanitizerTests`, `TerminalDelegateProxyLinkTests`,
  `TerminalDelegateProxyTitleTests`, `TerminalTitleSequenceTests`, `TerminalPasteboardTests`,
  `SwiftTermSessionViewTests` (`oscFiftyTwoWriteIsNeverForwarded`, `oscFiftyTwoReadSendsNothingBack`).
- Counts and gate output: report [`tsec-harden-swiftterm.md`](../slp/reports/tsec-harden-swiftterm.md).

## References
- [DECISIONS — 2026-11-04 User decision: replace SwiftTerm with Kite's own terminal](../DECISIONS.md#2026-11-04--user-decision-replace-swiftterm-with-kites-own-terminal)
- Brief [`tsec-harden-swiftterm.md`](../slp/briefs/tsec-harden-swiftterm.md), report
  [`tsec-harden-swiftterm.md`](../slp/reports/tsec-harden-swiftterm.md)
- Code: `Packages/TerminalKit/Sources/TerminalKit/TerminalDelegateProxy.swift`, `TerminalLinkPolicy.swift`,
  `TerminalTitleSanitizer.swift`, `TerminalKitLimits.swift`, `WorkspaceLinkOpener.swift`
