# The Chat list is a view-based NSTableView with SwiftUI rows, not a LazyVStack
- **Date:** 2026-12-02
- **Author:** Peer P3 of CHATVIEW (decided by the brief's measured spike); recorded by Peer P3

- **Context:** CHATVIEW design §5 and brief P3 item 2: the Chat view shows a session's items (a 300 MB transcript
  has about 40k), appends live items while following the bottom, and rows above the viewport change height (an
  expanded tool call, a "Show All" result). Budget (design §7): a live append costs under 16 ms on the main thread.
  The brief asked for both candidates measured on a 10k-item invented fixture before picking.
- **Decision:** `ChatListView` (an `NSViewRepresentable`) hosts `ChatListController`: a view-based `NSTableView`
  (`ChatTableView`, never first responder, no selection) whose cells are `NSHostingView`s of `ChatRowView`. Row heights
  are measured once per row id, row revision and width with an `NSHostingController.sizeThatFits` sizer
  (`ChatRowHeights`). The view model records its changes in `ChatListJournal` (append, update of one row, reload); the
  controller inserts appended rows and scrolls to the bottom when it was there, re-measures an updated row and
  scrolls by the height change when that row is above the first visible point, and reloads otherwise. Image
  thumbnails reserve their final size from the image header, so they never change a row's height.
- **Spike (scratch package, not in the repo; Apple M4 Pro, release build, 10k invented rows of wrapping text with a
  code block on every fifth, 700 × 800 pt window, 30 appends of 20 rows each; two runs each):**

  | measure | LazyVStack in ScrollView | NSTableView, measured heights |
  |---|---|---|
  | first render, bottom visible | 15.0 / 16.1 ms | 56.3 / 59.0 ms (92.7 in a first run) |
  | append 20 rows, main thread (median / max) | 12.5 / 42.4 ms, 11.5 / 41.8 ms | 9.6 / 36.9 ms, 12.0 / 35.9 ms (11.1 / 15.0 in a first run) |
  | last row visible after an append | missed 2 of 30, both runs | missed 0 of 30, all runs |
  | row above the viewport grows by 300 pt | 0 pt (the grown row was not realized yet) | 0 pt (scroll compensation; 3–29 ms) |

  An `NSTableView` with `usesAutomaticRowHeights` missed the bottom 22 of 30 times and was dropped. The runs were made
  while another task held both heavy slots (a perf audit), so the maxima are noisy; the medians and the misses
  repeat.
- **Alternatives considered:** `LazyVStack` in a `ScrollView` with `defaultScrollAnchor(.bottom)` and
  `ScrollViewReader.scrollTo` on append: simpler and faster to first render, but follow-bottom was not reliable
  (2 of 30 appends left the newest row out of view) and it gives no control over anchoring when a row above changes
  (SwiftUI decides from estimated heights). Its append maxima were also above budget in every run. A table with
  automatic row heights: unreliable bottom (above).
- **Consequences:** the list is AppKit plus one hosting view per visible row; rows must be pure functions of the view
  model's state, and every change that can move a row's height goes through the journal (`ChatViewModel.bump`).
  Rows do not inherit SwiftUI's environment, so the list passes the palette, text size, locale and code font
  (`ChatRowEnvironment`); a change of any of them re-measures all rows. A width change marks every row's height
  changed (`noteHeightOfRows`), so a live resize re-measures the drawn rows only. The losing spike code was never
  committed. Watch: the append maxima (about 36 ms under load) are above the 16 ms budget; the medians are within
  it. Re-measure on an idle machine with the real rows (P4's live check) before tuning.
