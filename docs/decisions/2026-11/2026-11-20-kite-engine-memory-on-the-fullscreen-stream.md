# Kite engine memory on the fullscreen stream (KE-E; Lead decisions)
- **Date:** 2026-11-20
- **Author:** KE-E; Lead decisions

- **The KE-D fullscreen memory row (Kite 10.0 vs SwiftTerm 2.2 MiB) is judged a harness artefact, not a gap.** A
  per-region split (`TermPerfRegions`) shows the Kite difference is the one viewport-sized bitmap store that a direct
  `draw(_:)` keeps for `shiftUp`, while SwiftTerm's layer in a deferred, never-shown window gets no contents at all.
  Through AppKit's real display cycle (`defer: false` window, never shown) the view costs Kite 11.2 MiB and SwiftTerm
  22.7 MiB fullscreen (15.1 vs 48.6 MiB classic; SwiftTerm's layer takes an 18.8 MiB RGBAh IOSurface). The audit row
  uses the real-cycle numbers. Reason: measured, both engines in the same window and cycle.
- **`updateLayer()` drops a bitmap store left by an earlier direct `draw(_:)`** (`dropBitmapStore()`); the next such
  draw makes a new one and draws it in full. Reason: the layer shows its own surface, so the bitmap store was a second
  9 MiB copy for the life of the window. How often the app reaches that path is not measured (`cacheDisplay` does not).
- **The `draw(_:)`-path store stays.** Reason: it is what makes scrolling by `shiftUp` cheap on that path; it is not
  held alongside the layer surface any more.
