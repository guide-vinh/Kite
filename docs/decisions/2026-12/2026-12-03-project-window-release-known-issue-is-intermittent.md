# The kept closed project window in ProjectWindowReleaseTests is an intermittent known issue
- **Date:** 2026-12-03
- **Author:** Peer HYGIENE (PO full authority 2026-11-24, decided by the Peer per its brief); recorded by the Peer

- **Context:** `closingTheWindowReleasesItsViewsAndWorkspaces(projectCount: 1)` failed once with "Known issue was not
  recorded" (faults run 2): the closed window was released within the 2 s wait, which `withKnownIssue` reports as a
  failure. The suite's comment said AppKit keeps a window that was on screen. Measured with a probe (6 iterations): the
  `ProjectWindowView` test window is never ordered on screen (not visible, occlusion not visible) and is still alive 6 s
  after the close; so it is kept by a holder that is not "was on screen", and is released now and then.
- **Decision:** That `withKnownIssue` is `isIntermittent: true`; the suite comment says what was measured. Every other
  expectation (each project's hosting view, each workspace, the root hosting view released) is unchanged and still
  required; `anAppKitOnlyWindowShownThenClosedIsAlsoKept` stays a strict known issue (never seen released).
- **Alternatives considered:** Ordering the window on screen to make it "always kept": rejected, the measured holder is
  not the on-screen one, so it would not make the outcome deterministic. Longer or shorter waits: the release is the
  wanted outcome, a wait cannot make it a failure or a certainty.
- **Consequences:** If the holder is ever found and fixed, the known issue can go; the test then passes either way.
