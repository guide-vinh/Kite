# LC2 harness: copy's updater off, network stops the run, lock pause, focus wait
- **Date:** 2026-11-24
- **Author:** Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.

- **Who:** Supervisor (PO full authority 2026-11-24), recorded by the LC2 Lead.
- **Context:** run 20261124-1634: the copy's PID opened TCP 185.199.109.133:443 (Sparkle feed check); a screen lock
  aborted the run; the PO's Kite took focus during V1.soak; many checks were stale against today's UI.
- **Decision:** (1) Sparkle off in the copy only: Info.plist `SUEnableAutomaticChecks`/`SUAutomaticallyUpdate` = NO
  and the copy's own domain `com.kite.app.agentcheck` (Kite's updates setting off, both Sparkle keys NO) before every
  launch, read back or no launch; never `com.kite.app`; the real app's Sparkle (N1) unchanged. (2) Any internet
  socket of the copy's process tree stops the run (exit 4) naming host:port. (3) V1.updater checks "updater present,
  checks off". (4) `caffeinate -dimsu -w <harness pid>` for the whole run; a lock pauses (poll 30 s, max 2 h) and the
  check reruns. (5) Focus loss: wait for the copy (poll 5 s, max 10 min), else NOT RUN; never activate other apps.
  (6) Stale checks updated against today's source; B was a check geometry error, not an app defect.
- **Alternatives considered:** removing SUFeedURL from the copy (rejected: "updater present" would no longer be
  observable); aborting on lock (rejected: loses the run).
- **Consequences:** reruns can lengthen the run (V1.soak up to 35 min per try); writes go to the copy's domain only.
