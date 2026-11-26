# Run segment details (S47 Peer 2, [design choice]; the Lead confirms or changes them)
- **Date:** 2026-11-20
- **Author:** S47 Peer 2, [design choice]; the Lead confirms or changes them

- **A file event "names a manifest" by stamps.** The watcher's events name folders, not files, so `RunManifestProbe`
  compares the modification date and size of the manifest names in the event's folders (root names in the root,
  `Package.swift` down to the locator's depth) with those taken at the last detection, after a 500 ms debounce.
  Reason: an edit to `README.md` or a source file never re-reads the manifests; an added, edited or removed manifest
  does. The names come from FileSystemKit's parsers, so the two lists cannot drift.
- **A nested Swift package's tasks keep the detector's names** (`build (Packages/Core)`, `test (Packages/Core)`) in
  the one Swift group; the run tab is named the same. Reason: the ids stay unique and the row says which package.
- **A shell still `.waiting` 3 s after its tab opened counts as "no shell integration"** (Read Output offered); a
  later `.active` hides the note again. Reason: zsh marks its first prompt well within that; a broken setup never does.
- **A single click on a problem row opens it** (as a Find in Files result does); a task row needs a double click,
  Return or its Run button, so a click never starts a process.
