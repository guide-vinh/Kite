# 0039 — Diff tabs: an `EditorTab` with a diff, drawn by a row-virtualized AppKit view in EditorKit
- **Status:** Accepted (pending Supervisor review of step 29B)
- **Date:** 2026-11-07

## Context
- Step 29 asks for a diff in the editor's tab bar (git spec §7): preview rules, close, ⌘W, tab switching, the tab
  menu and Recent Files must all keep working, and diffs must not be remembered at relaunch.
- Tabs were built around `EditorViewModel` (ADR 0026): `EditorTab.editor` is not optional and about twenty call sites
  read it (`isDirty`, save, close questions, disk checks, file events).
- The lines must stay smooth at `GitKitLimits.diffMaxLines` (20,000) with word emphasis, syntax colours, two line-number
  columns, split columns with one vertical scroll, and the editor's find bar (spec line 111). CLAUDE.md §2 puts
  editor views in AppKit.

## Decision
- **A diff tab is an `EditorTab` with `diff: DiffTabViewModel?` set.** Its `editor` never opens a document, which is the
  state every path already handles for a restored tab that is not loaded yet: not dirty, no document, events and disk
  checks do nothing, Save and Go to Line disabled. So one tab bar, one `activeTabID`, one preview slot, one close
  path, one ⌘W route, one context menu, with these exceptions, each in one place:
  - `isShowing(_:)` is `false` and `moved` / `isAtOrInside` ignore a diff tab: opening a file from the tree opens its
    editor tab, and a rename in the tree leaves the diff on the old path (git then reports what happened there).
  - `activeEditor` is `nil` on a diff tab.
  - `persist()` writes file tabs only. With a diff tab active, the last used file tab is remembered as active.
  - `recentFiles` lists file tabs only: Recent Files opens a file, never a diff.
  - `remove` and preview replacement call `diff.cancel()`, so a closed tab's load cannot finish into it.
- **Identity.** `DiffTabKey` = path bytes + `DiffTabSide` (`unstaged`, `staged`, `untracked`, `conflicted`). A rename's
  source travels with the key but is not part of its identity. `EditorTabsViewModel+Diff` finds tabs by key.
- **Preview.** One slot for both kinds of tab: a diff preview replaces a clean file preview and the reverse. A single
  click on a Changes row always opens the diff as a preview, also with "Use preview tab" off (brief 29B r4 "single
  click = preview"): that setting is about files, and a permanent tab per row clicked would fill the strip.
- **Hunk keys from the list.** ⌥↓ / ⌥↑ also act on the active diff tab with focus in the Changes list (`onKeyPress`), so
  a click on a row, which leaves focus there, can be followed by reading; `ShortcutContext.diff` overlaps `.changes`. With
  no diff tab active the list keeps the key.
- **Following the file.** On each status, a tab whose side no longer lists the file moves to the side that does
  (`DiffTabSide.following`), which covers Stage file, Unstage file, Mark resolved and the row buttons. With nothing on
  any side it stays and shows "No changes". If the target side already has a tab, this one closes in its favour. After
  a chip the list selects the file's new row, so list and tab agree; a row's own button keeps the successor rule.
- **Lines.** `DiffLinesView` in EditorKit: a flipped `NSView` per column inside an `NSScrollView`, drawing only rows in the
  dirty rect with CoreText; row tops are arithmetic on the hunk rows (`DiffRowGeometry`), so no per-row table or
  subview exists. Line numbers and the bar are an `NSRulerView`, so they stay when the code scrolls sideways; the sign
  column scrolls with the code, because hunk headers must start at it (spec §7). Split is two such columns, level
  through bounds notifications, each with its own horizontal scroll.
- **Find.** `DiffColumnView` is an `NSTextFinderClient` over `DiffColumn.text`, with the scroll view as find bar container:
  the system bar the editor's text view uses. In split, find works per column (the focused one).
  `NSTextFinder` marks matches only by dimming through an overlay made for text views, and its dimming is off here, so
  the column draws them itself from `incrementalMatchRanges` (KVO): every match on `NSColor.findHighlightColor`, the
  current one on `systemOrange`, both with black text as the system's highlight has. While the bar has the keyboard the
  finder reports its current match only through `scrollRangeToVisible`, so that call sets the selection. The finder
  ends its marking when the keyboard leaves the bar (measured here, not compared with the editor), and new text is searched again only while the
  bar has the keyboard (asking takes the keyboard). A split column stays level with the one beside it while that
  one's bar pushes its rows down, which leaves a blank strip above the other column.
- **Off the main thread.** `DiffTabLoader` runs detached: service calls, `DiffRowBuilder`, `DiffWordEmphasis`, syntax
  tokens, and the comparison with the content shown. The main thread only assigns the finished value.
- **Pure types in EditorKit.** They need only CoreKit's git models, and the kit stays free of GitKit.
- **`DiffViewHandle`** is to a diff what `EditorBuffer` is to an editor: it outlives the view and keeps the document, the
  scroll position and pending focus and find requests.

## Alternatives considered
- **`editor: EditorViewModel?` or an `enum` content** — rejected: about twenty call sites change for a state that already
  exists, and each is a chance to break a dirty-tab question. The price is one idle `EditorViewModel` per diff tab,
  which holds no document.
- **A second tab collection for diffs** — rejected: two activation orders, two preview rules, and ⌘W must choose.
- **`NSTextView` holding the diff text** — rejected: find and selection would come free, but full-width bands,
  rounded emphasis, per-kind row heights and aligned split columns all fight TextKit, non-contiguous layout only
  estimates positions, and one minified line lays out slowly on the main thread. The view's own selection, copy and
  find client came to about 250 lines.
- **SwiftUI `LazyVStack` / `List`** — rejected by the brief; also no find bar.

## Consequences
### Positive
- Dirty-tab flows are untouched by construction. Cost on the main thread does not depend on the row count.
### Negative
- Selection, copy and accessibility of the lines are Kite's own code, simpler than `NSTextView`: no caret, no drag
  and drop, no services menu.
- Syntax state restarts at each hunk: a comment opened above a hunk is not known to it.
### Follow-ups
- Hunk staging (user decision: later).

## Evidence
- Report [`29B-git-ui-r4.md`](../slp/reports/29B-git-ui-r4.md).

## References
- Brief [`29B-git-ui-r4.md`](../slp/briefs/29B-git-ui-r4.md); ADR 0026, 0029, 0030; `docs/design/git/spec.md` §7.
