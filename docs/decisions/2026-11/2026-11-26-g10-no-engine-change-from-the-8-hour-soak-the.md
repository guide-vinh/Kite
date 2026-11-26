# G10: no engine change from the 8-hour soak; the soak stays an opt-in target (G10 Peer; Supervisor, PO full authority 2026-11-24)
- **Date:** 2026-11-26
- **Author:** G10 Peer; Supervisor, PO full authority 2026-11-24

- *Context:* G10 ran four streams (agent, fast log, full-screen TUI, long lines) into four Kite sessions for 8 h
  (`make soak-terminal`, `docs/slp/reports/G10.md`). Memory stayed flat at about 146 MiB from minute 30 to minute 392,
  then 149.7 MiB. Scrollback and restore records stayed within their caps. There were 9 main-thread gaps over 50 ms:
  one at the first frames, four during other sessions' builds, and four at a clamshell sleep of the Mac. Replaying
  each stream alone past its stall point gave no frame over 13 ms and no growth.
- *Decision:* No Kite code change. No cap or budget changed. The soak and its replay probe stay opt-in, outside
  `make test`, `make perf-terminal` and the gate.
- *Alternatives considered:* Tune the renderer or engine for the 50 to 141 ms gaps. Rejected: the replays show the
  content does not cause them. Put the soak in the gate. Rejected: it runs for hours and needs a quiet machine.
- *Consequences:* Rerun `make soak-terminal` before a release, or after engine, scrollback or restore changes. Run it
  with the lid open on power: a clamshell sleep shows up as a multi-second gap.
