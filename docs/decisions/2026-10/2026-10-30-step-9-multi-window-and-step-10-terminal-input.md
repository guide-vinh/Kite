# Step 9 (multi-window) and step 10 (terminal input) merged
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Verified by the Supervisor:** clean gate exits 0 after both merges; 645 tests (CoreKit 42, ProcessKit 69, GitKit 79, FileSystemKit 38, TerminalKit 66, App 351); lint and verify-pins pass. A stray `com.kite.app.livecheck` preferences file left by the step-9 live check was removed.
- **Step 10:** the user's `git push` → `git puâh` (OpenKey Telex) was NOT reproduced in 48 synthetic sequences, so it is still open and needs a live repro with the user. Fixed two real IME bugs: attributed `insertText` dropped, and Press-and-Hold not replacing the base letter. Symbol fallback (`✻`/`⎿`) works for regular weight only.
- **Pending user decision:** a SwiftTerm change (vendor patch or pin bump) for the 3 pt line gap and for bold/italic symbol fallback.
- **2026-10-30 update:** the user confirmed live that typing `git push` with OpenKey now works in the build with the step-10 fixes. Most likely cause (inferred, not proven): the dropped attributed `insertText` from the input method, fixed in `KiteTerminalView`. Marked resolved.
