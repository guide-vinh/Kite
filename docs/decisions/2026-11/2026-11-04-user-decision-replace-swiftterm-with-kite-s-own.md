# User decision: replace SwiftTerm with Kite's own terminal
- **Date:** 2026-11-04
- **Author:** User (per the title)

- **Decision (user):** stop depending on an outside terminal library for security reasons. Write Kite's own terminal (PTY + VT/xterm emulator + AppKit renderer) inside TerminalKit, with no third-party code. Keep SwiftTerm behind a switch until the own terminal runs Claude Code, vim, htop, less and git well, then remove SwiftTerm and its pin.
- **Why (user):** worry about supply-chain risk. Facts checked at pin `464df52`: SwiftTerm has ~41k lines in 77 files; its `Package.swift` also resolves swift-argument-parser, swift-docc-plugin and runs a build-time `SwiftTermBuildInfoGenerator` plugin; it has OSC 52 clipboard handling and opens links via `NSWorkspace.shared.open`. No network APIs found in its sources (grep for URLSession/Network).
- **Plan (Supervisor):** first an architecture ADR + spec + test plan (no code), then implementation in steps. Security defaults: OSC 52 clipboard write off, links open only on ⌘-click, titles sanitized, bracketed paste.
- **ADR:** [0031](../0031-own-terminal-emulator.md) (Proposed). Spec: [`spec/terminal-emulator.md`](../../spec/terminal-emulator.md). Plan T1–T20 and questions Q1–Q15: [`slp/briefs/T0-own-terminal-plan.md`](../../slp/briefs/T0-own-terminal-plan.md).
