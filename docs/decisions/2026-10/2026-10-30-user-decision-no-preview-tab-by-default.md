# User decision: no preview tab by default
- **Date:** 2026-10-30
- **Author:** User (per the title)

- **Decision (user):** a single click on a file opens it in its own permanent tab, as in Xcode and JetBrains. The VS Code-style preview tab from step 18 is off by default. A Settings → General option "Use preview tab" turns it back on. This amends the 2026-10-30 "Editor tabs" choice.
- **Reason:** with the preview tab on, the user saw at most 2 tabs, because each single click replaced the preview. There is no tab limit; `Limits.maxRestoredEditorTabs` = 20 only caps the tabs restored on relaunch.
