# The Files tree watches its root and open folders directly, beside the file event stream
- **Date:** 2026-12-26
- **Author:** Supervisor (PO full authority 2026-11-24); recorded by the DIRECTWATCH Peer

- **Context:** the live row `treefiles/a5-busy` wants a new file in the tree within 1000 ms (1500 ms while 30 open folders
  are written). fseventsd delivers the event 71 to 1520 ms after the write, to every listener at the same time, whatever
  the stream's flags (12 hosted rows, `2026-12-26-file-events-are-not-deferred.md`). A kqueue vnode source on the folder
  reported the same writes within 1 ms. On top of that, a file event waits in `FileEventBacklog` while an earlier one
  lists its 30 folders.
- **Decision:** `FolderWatcher` (CoreKit), implemented by `VnodeFolderWatcher` (FileSystemKit): one vnode source per
  folder for the project root and the expanded folders whose rows are visible. The tree lists a changed folder itself
  (`FileTreeViewModel+OpenFolders`), not through the backlog. FSEvents stays the full, recursive source; git, the
  editor tabs and the index use only that.
  - A change is reported 50 ms after the last one, 200 ms after the first at most (`FileSystemTiming`).
  - At most 64 folders (`FileSystemLimits.maxWatchedFolders`), shallow ones first, counted over **all** open projects:
    each holds a file descriptor and an app starts with 256. A project's root is always watched. A folder over the
    limit, or one that cannot be opened, relies on FSEvents; no error is shown.
  - A folder has one direct listing at a time. A change or a file event for it that comes meanwhile lists it once more
    afterwards: the tree applies only a folder's newest listing, so starting another one each time would show nothing
    while a program writes faster than a listing takes.
- **Alternatives considered:** other FSEvents flags, latency 0, flushing (measured, no help); a limit per project (four
  projects with 64 folders each would use up the app's descriptors); raising the app's descriptor limit (child
  processes, the terminals' shells included, inherit it); a longer limit for the live row (hides a delay the user sees).
- **Consequences:** a change in an open folder is usually listed twice, once directly and once for the file event; equal
  rows update no view. A write into an existing file is not a change of its folder and is not reported directly. Git
  colours still follow the file event, so they can come later than the row.
