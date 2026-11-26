# Step 16: project window restoration
- **Date:** 2026-10-30
- **Author:** Not recorded.

- **Decision:** project windows set `NSWindow.isRestorable = false`; Kite's `projects.open` list is the only restore source.
- **Reason:** the system restored project windows without their URL, giving two windows per project after a relaunch.
