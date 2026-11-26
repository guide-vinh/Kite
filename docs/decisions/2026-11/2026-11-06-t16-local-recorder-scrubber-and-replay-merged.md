# T16 local recorder, scrubber and replay merged
- **Date:** 2026-11-06
- **Author:** Not recorded.

- **Decision:** Merged T16 into main, following Q8 (recordings stay local).
- **Build targets:**
  - `make run-termrec` launches a renamed recorder build: "Kite TermRec", bundle id `com.kite.app.termrec`, compiled with `-DKITE_TERMINAL_RECORDER`.
  - The recorder is absent from the normal build. A symbol gate in `make build` checks this.
- **Recordings:**
  - stored in the gitignored folder `recordings/`;
  - a lint gate and a pre-commit hook refuse any tracked recording;
  - `make scrub-claude` and `make replay-claude` are local only and fail loudly when no recordings exist.
- **User procedure:** `docs/slp/T16-recording-procedure.md`.
- **Latent bug found and fixed:** every captured environment variable was passed to terminal shells. Keys starting with `KITE_TERMREC_` are now dropped, with tests.
- **Supervisor clean gate:** exit 0. TerminalKit 731, ProcessKit 74, App 1410.
- **Still pending:**
  - the user's real recordings;
  - the Shift+Enter / kitty decision, taken from the `replay-claude` decision paragraph;
  - the TE-SEQ "Needed by" update;
  - judging the SwiftTerm vs Kite differences already visible on synthetic data: cursor after 1049, the 1004 report, the kitty reply, DA1/XTVERSION, the OSC 11 terminator.
