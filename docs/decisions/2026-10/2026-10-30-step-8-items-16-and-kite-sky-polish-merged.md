# Step 8 items 1–6 and Kite Sky polish merged
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Verified by the Supervisor:** clean gate exits 0; 599 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38, TerminalKit 40, App 331). Probe: removing the `isRunning` reset makes `startAgainAfterTheViewTaskEndsWatchesAgainAndAppliesEvents` fail (4 expectations); restored. Cold launch (Debug, new process, 3 runs): 161 / 168 / 308 ms, under the 1 s budget.
- **Open for the final review (item 7):** a `start()` that arrives before the cancelled run unwinds returns at once (theoretical race); `FileIconProviding` is still an App protocol (it returns `NSImage`); the `✻`/`⎿` glyph fallback needs a TerminalKit font-cascade change; the launch was not measured on a Release build or on macOS 14.
