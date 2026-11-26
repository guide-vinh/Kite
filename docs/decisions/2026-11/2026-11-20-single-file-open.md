# Single-file open (SFO; Supervisor decisions)
- **Date:** 2026-11-20
- **Author:** SFO; Supervisor decisions

- **File > Open File… is ⌥⌘O in both keymap presets**; ⌘O stays Open Folder. Reason: ⇧⌘O is JetBrains Go to File;
  ⌥⌘O is free in both presets and not reserved by the system.
- **With no project window on screen, a file opens its parent folder as a project, then the file in a tab — except
  when that folder is the home folder, a volume root or `/`**: then the open is refused with a Welcome banner message.
  Reason: those folders are too broad for a project, and Kite has no project-less window.
- **Several files at once open in turn; the last one is active.** Reason: matches one-by-one opening.
- **A file outside every open project is a normal tab of the current window's active project** (restored with it);
  it gets no live FSEvents watching and is checked against the disk on tab and app activation. Reason: no new watcher
  per file; the existing checks already cover the common case.
- **Files are a `CFBundleDocumentTypes` entry `public.data`, role Editor, `LSHandlerRank` None.** Reason: Dock drops
  and `open -a` work, and Kite never becomes the default app for any file type.
