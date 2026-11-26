# LC2: Accessibility and Screen Recording granted to Kite.app
- **Date:** 2026-11-24
- **Author:** PO (grant), Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.

- **Who:** PO (grant), Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.
- **Context:** the live-check harness runs in an agent shell hosted by `/Applications/Kite.app`; macOS attributes
  Accessibility and Screen Recording to that app. A stale TCC entry for a different Kite copy blocked two attempts.
- **Decision:** the PO granted both to `/Applications/Kite.app` on 2026-11-24 for LC2.
- **Alternatives considered:** a separate host app with its own grants (more setup); no live check (leaves live-only
  features unverified).
- **Consequences:** every process in a Kite terminal tab inherits these permissions. The Supervisor recommends the PO
  revoke both after LC2 finishes. A copy with Sparkle active reached the network once (see LC2.md); the harness must
  neutralise Sparkle before any rerun.
