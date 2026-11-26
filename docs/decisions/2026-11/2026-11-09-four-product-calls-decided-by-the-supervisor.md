# Four product calls decided by the Supervisor (delegated by the user)
- **Date:** 2026-11-09
- **Author:** delegated by the user

The user handed these four to the Supervisor. To be built in step 39.
- **Commit success: toast only.** Remove the success line; the toast says the same thing and the commit shows in history.
- **Find in a split diff searches both columns.** Matches run in reading order: top to bottom, left before right on a row.
  Reason: searching one column reports "no results" for text that is on screen.
- **⌘W with focus outside the terminal and editor closes the active editor tab when one exists;** with no editor tab it stays
  the system's Close. Reason: from the Changes list, the diff tab is what a user means, and closing the whole project window
  is the costlier surprise. This changes the rule in `CloseCommandRouter` accepted at step 7c.
- **Q10, terminal bell: visual only, no sound.** The tab flashes; a tab not in view keeps a mark until it is viewed; Reduce
  Motion gets the mark without the flash. Applies to both terminal engines, with the rate limit required by SEC-13.
  Reason: a bell from a background tab (Claude Code waiting) is useful, and a sound from many tabs is not.
