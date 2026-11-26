# Step 27 Floating Glass piece A (Supervisor)
- **Date:** 2026-11-05
- **Author:** Supervisor

- Temporary: the shell material is drawn twice (NavigationSplitView's own sidebar surface + our shell) until Kite's own split view replaces NavigationSplitView after step 25 merges.
- Minimum window stays 640×420 (800 wide with the rail expanded); Fable spec's 1040×640 not adopted.
- Launch measured on a renamed copy (`com.kite.app.livecheck.fga`) by PID: 183 / 242 / 770 ms (min/median/max).
