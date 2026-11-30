# The app test host never touches ~/Documents: DerivedData outside the checkout, source guards under the terminal
- **Date:** 2026-11-30
- **Author:** Supervisor (PO full authority 2026-11-24), brief TESTFIX; recorded by the Peer

- **Context:** `make test` from a checkout under `~/Documents` hung "before establishing connection", or the source
  guards read nothing after a 10 h watchdog (LC2, TESTHANG). The ad hoc Debug test host (`com.kite.app`) is launched
  by launchd, so it is its own responsible process for privacy (TCC). It loaded its frameworks from
  `build/DerivedData` inside the checkout, and `CursorStackGuardTests`, `GitChangesGuardTests` and
  `VietnameseWordingTests` read `App/` and `Packages/` through `#filePath`. Each of those reads needs a Documents-folder
  prompt. The prompt can stay hidden behind other windows, and an answer never lasts, because every ad hoc build has a
  new code signature. Rules: CLAUDE.md §4 (no hardcoded paths), §8 (no test depends on the machine's state).
- **Decision:**
  1. The app's DerivedData (`make build`, `make test`, `make run`, the gate's timing reruns, the render batches) is
     `~/Library/Developer/Kite-DerivedData/<checkout folder name>-<8 hex of the SHA-1 of its physical path>`, printed
     by `scripts/derived-data-path.sh`; the `Makefile` (`DERIVED_DATA`), `scripts/gate.sh`,
     `scripts/render/run-renders.sh` and `.github/workflows/gate.yml` (its clean step) use it. `make clean` removes
     it; the local tools `build/tools/peer-clean.sh` and `build/tools/clean-merged-worktrees.sh` (not in git) remove it
     with the worktree's caches. The other DerivedData folders (`-bench`, `-release`, `-dist`, `-termrec`) stay in
     `build/`: no hosted test runs from them.
  2. The three source guards leave the hosted bundle and become `scripts/check-app-sources.py`, run by
     `make test-app-sources` (part of `make test`) under the terminal's own grant. Same rules and the same thresholds
     and messages ("the guard must really read the sources/catalogs/Vietnamese values", the file name, the catalog,
     key and value). `scripts/test-check-app-sources.sh` runs the real tree and a sabotaged copy for each rule.
     `CursorStackGuardTests` keeps its hosted check of `PointingHandCursorView`; `GitChangesGuardTests.swift` and
     `VietnameseWordingTests.swift` are deleted. This replaces the mechanism named in ADR 2026-11-27
     vi-uses-thu-muc-not-folder; its rule is unchanged.
  3. New hosted tests must not read the checkout (no `#filePath` paths, no repository-relative reads). A check that
     needs repository files is a script or a package test.
- **Alternatives considered:**
  - Answer the prompt or grant Kite Documents access: ruled out (never touch TCC), and an ad hoc build loses the grant
    on the next build.
  - Only move DerivedData: TESTHANG showed the guards then wait on the same prompt for their `App/` reads.
  - Copy the sources into the test bundle as resources: more build machinery, and the guards would check a copy.
  - Package tests for the guards: a kit would have to know `App/`, against the dependency direction (CLAUDE.md §2).
  - Xcode's default DerivedData (`~/Library/Developer/Xcode/DerivedData`): shared with every other Xcode project and
    named by Xcode, so the cleanup tools could not find one checkout's folder reliably.
- **Consequences:** a checkout's DerivedData no longer goes away with `rm -rf` of the checkout; remove it with
  `make clean`, `peer-clean.sh` or `clean-merged-worktrees.sh`, or by hand under `~/Library/Developer/Kite-DerivedData/`.
  Kill a stray Debug app by its path under that folder, no longer by `build/DerivedData`. Old `build/DerivedData`
  folders in existing checkouts are no longer used; `peer-clean.sh` still removes them.
- **Known residual (TESTFIX runs, 2026-11-30):** in each of two full `make test` runs the test host made one
  Documents request, `preflight=yes`. A preflight never shows a prompt and never waits; it was answered at once. It
  is not Kite code reading the checkout. Apple's Thread Performance Checker reported one "Hang Risk": `NSCondition
  waitUntilDate:` on the main thread, under `FocusOnAppearTextField.restorePreviousFocus()` ←
  `QuickOpenField.makeNSView` closure ← `BranchPopupViewModel.close()` ← the test's `BranchSnapshotWindow.close()`.
  The checker then starts a Spotlight query from the host, and 20 ms later sandboxd preflights the host's Documents
  access. Why Spotlight leads to a Documents check is not known: no other checkout's `Kite.debug.dylib` has the host's
  UUID. XcodeGen 2.46 has no test-action key that turns the checker off. The fix to try next is to remove the
  priority inversion in that close path.
