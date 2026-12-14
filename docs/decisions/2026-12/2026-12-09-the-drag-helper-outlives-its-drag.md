# The live checks' drag helper lives on for 2 s after its drag
- **Date:** 2026-12-09
- **Author:** Supervisor (brief DRAGCRASH); recorded by the dragcrash Peer

- **Context:** Kite died with "BUG IN CLIENT OF LIBMALLOC: memory corruption of free block" after tree row drags to another
  app and after Finder-style drops on the tree, in hosted live checks only. The PO's installed 0.1.14 never crashed.
- **Finding (hosted runs, macOS 27.0.1):**
  - Old code too: the shipped 0.1.7 and 0.1.14 crash as often as today's Debug build when the drag is driven the way the
    harness did it, and none of them crashes when a person's way is copied (0 crashes in 144 received drops; run 48202769453).
  - The trigger is the helper app on the other side of the drag (`kite-drag-source`) being ended right after the drop
    while the pointer is moved away. Neither part alone crashed (0 of 64 each); AXEnhancedUserInterface and AX reading
    did not matter (run 48210122336).
  - Mechanism, from a stack caught live with a preloaded watcher (run 48210078224): the helper's message port dies →
    HIServices `RemotePortInvalidationCallback` → `CoreDragTerminate` → `CoreDragEndDragging` → slide-back animation runs a
    nested run loop → the queued "drop ended" message calls `CoreDragEndDragging` a second time → AppKit completes the
    session and `NSDraggingSession` is freed with its 712-byte CoreDrag record → the outer call goes on writing flag bits
    into the freed record (`FinishEndDragging` clears 0x14000002 on 27.0.1). All 33 crash reports have a block in the
    768-byte class and exactly these flag bits differing. No Kite code is on that path.
- **Decision:** `DragSourceProcess.finish()` ends the helper `Timing.dragHelperLinger` (2 s) after its drag; `dropfiles`
  (and `rowout` where it exists) call it. Kite's app code is unchanged.
- **Alternatives considered:** Retaining the drag session in Kite: SwiftUI owns it, and the fault is in HIServices; a
  real app that quits at the drop is rare. Turning off AX in the harness: not the trigger.
- **Consequences:** Control in one run (48218616642): the helper ended at the drop, 6 crashes in 9 launches (45 drops);
  ended 2 s later, 0 in 9 (72 drops). With the fixed harness, treefiles/h1-drop, h5-replace, h6-many and 8 × rowout
  passed, 64 row drops out, 0 crashes (48218836130). The wait-for-the-end-of-the-drag in `TreeDropView`
  (2026-12-08-files-dropped-on-the-tree-are-copied) was likely answering this same helper exit; it stays, but its crash
  evidence is not proof that Kite needs it. Not tested: macOS 27.2.1.
