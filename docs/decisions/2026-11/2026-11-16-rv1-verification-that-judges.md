# RV1: verification that judges (Lead decisions)
- **Date:** 2026-11-16
- **Author:** Lead decisions

- **Layout audit from two trees.** AppKit views plus the in-process accessibility tree of SwiftUI hosting views.
  SwiftUI builds that tree only after `AXEnhancedUserInterface` is set on the test process's own `NSApplication`
  (`LayoutElementCollector.enableAccessibility`); nothing outside the process changes (no preference, no TCC, no AX
  client). Reason: SwiftUI `Text` has no `NSView`; the view tree alone sees almost no label.
- **Checks are conservative lower bounds.** SwiftUI truncation is judged by the label's width in the regular system
  font at the size the frame's line height implies; contrast takes the colour covering ≥ 2 % of the frame with the
  largest ratio. A miss is possible, a false alarm is rare. Thresholds live in `LayoutAuditLimits`; accepted findings
  in `LayoutAuditException.all`, each with a reason, reviewed by the user.
- **Audit in `make test`.** Snapshot suites run in audit mode without `KITE_SNAPSHOT_DIR` (reduced matrix, no PNG);
  `KITE_LAYOUT_AUDIT=0` is a local escape hatch, never used in a gate.
- **Reduced matrix by default.** Of the axes a test varies (appearance, text size, locale, theme), the all-normal and
  the all-worst combinations; states (shots, narrow, sidebar) all stay. `KITE_RENDER_FULL=1` renders everything.
- **Targeted renders follow changed lines (P2).** `render-suites` maps changed lines to the members they are in and
  closes over references; the brief's whole-type graph stays as `--coarse`. Unit-test files are not render input.
  Non-Swift render inputs select every suite. Reason: almost every UI change touches a shared constants file, which at
  type level selects every suite.
- **Clustering (P2).** Single linkage within one image size: boxes with IoU ≥ 0.5, or the same screen family with a
  gap ≤ 3 % of the longer side. An image near a same-family change is clustered, not an outlier.
- **Interaction defects stay in LC1** (`scripts/live-check/`); renders cannot show them.
- **Snapshot-fixture windows drop their content controller after close (P3).** Only for windows opened while a test
  declared under `AppTests/Snapshots/` runs; every other test keeps the shipped teardown that
  `ProjectWindowReleaseTests` documents (UX1 review C m8). Reason: hosting every fixture in one `make test` process
  ran AttributeGraph out of data space (`GitCommitSnapshotTests`), as in the step 50 renders.
- **`SidebarSelectionStateTests`' opt-in probe stays render-only** (`isRendering`). Reason: in audit mode it would
  activate the app and steal focus in every `make test`.
- **Always-full suites:** `TextSizeSnapshotTests`, `ThemesOverviewSnapshotTests`, `SettingsSnapshotTests`
  (`RenderMatrix.alwaysFullSuites`), in renders only.
- **`make test` audits the worst variant only** (dark, Vietnamese, Extra Large, Kite Sky); renders audit everything
  they render (normal and worst by default). Reason: auditing both in `make test` doubled it (16 → 32 min); the
  normal variant of changed screens is audited by the gate's targeted render.
- **False alarms fixed at their cause (P4), each with a test:** a control wholly inside a sibling at least 4× its
  area is nested (pill close button), and a SwiftUI button and the unlabelled AppKit button that draws it are one
  control. Elements outside the visible rect of their scrolling ancestors are not judged (lazy rows). Text fields may
  reach 2 pt (their alignment insets) past their slot. SwiftUI text is measured in Kite's text-style fonts first.
  Contrast skips text that something drawn above it covers (scrim, popup card, judged from pixels), and never takes
  a highlight band or a binning split of the background as the text colour. P1's planted-defect tests pass unchanged.
- **Accepted findings (user review):** `LayoutAuditException+RV1Reasons.swift`, 4 groups (A1–A4), each measured on its
  render. A1 (the expanded rail row in the Floating Glass rows sheet tail-truncates a long branch line; the popover
  shows it whole) is a Lead design call.
- **Known flake, not RV1:** `RestoredScrollbackFeedTimingTests.kiteFeedsTheLargestRestoreWithinTheBudget`
  (TerminalKit) failed once at 0.0503 s against its stall budget under load; it passed in the other runs.
