# Scrollback: SwiftTerm follows the Settings length, default 20,000 (Supervisor rule 2026-11-15)
- **Date:** 2026-11-16
- **Author:** Supervisor rule 2026-11-15

- **Decision:** the Settings scrollback length (`terminal.scrollbackLines`, default now 20,000) applies to both engines;
  tabs of both engines follow a change while open (`TerminalScrollbackLength`; Kite: `KiteTerminalSession.followScrollback`,
  brief KE-C, 2026-11-20): a lower length drops the oldest lines at once, a higher one keeps every line.
- **Reason:** SwiftTerm kept its own 500 lines (step 50 X1b defect 1). Measured (X1b): SwiftTerm 70 MB per tab at 20,000
  lines and 171 MB at 50,000; Kite engine 14 / 21 MB. The 50,000 rule (under about 50 MB extra) fails, so 20,000.
