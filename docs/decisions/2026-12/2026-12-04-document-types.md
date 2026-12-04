# Kite is offered in "Open With" for text and source files, ranked Alternate, and opens them in their own project
- **Date:** 2026-12-04
- **Author:** Supervisor (PO full authority 2026-11-24; routing behaviour decided by the Supervisor); recorded by the
  OPENWITH Peer

- **Context:** The PO asked that Kite can be chosen to open `.js`, `.json`, `.xml` and `.md` files, registered with the
  OS. Kite already declared `public.data` as an Editor and `public.folder` as a Viewer, both with `LSHandlerRank` None
  (FR-PRJ-11, brief 42c): rank None lets a file be dropped on the Dock icon or passed to `open -a`, but Finder does not
  list the app under "Open With" for it.
- **Decision:**
  - `project.yml` (`targets.Kite.info.properties.CFBundleDocumentTypes`) holds the one list. Two new entries, role
    Editor, `LSHandlerRank` **Alternate** (listed in "Open With", may be made the default by the user in Get Info,
    never takes a default from another app):
    - "Source Code", by content type: `com.netscape.javascript-source` (.js, .mjs), `com.microsoft.typescript` (.tsx;
      .ts where the system maps it so), `public.json`, `public.xml`, `public.html`, `public.css`,
      `net.daringfireball.markdown` (.md, .markdown), `public.yaml`, `public.toml`, `com.apple.property-list`,
      `public.plain-text`, `public.source-code` (C family, Java, Ruby, SQL… by conformance), `public.shell-script`,
      `public.python-script`, `public.swift-source`.
    - "Source Code (by extension)": `ts`, `mts`, `cts`, `cjs`, `jsx`, `rs`, `go`, `kt` — extensions the system maps
      to no text type (`.ts` resolves to `public.mpeg-2-transport-stream`, the others to dynamic types), so no
      `UTImportedTypeDeclarations` is needed: TypeScript's `com.microsoft.typescript` is already declared by macOS, and
      an imported declaration could not take `.ts` from the system's own video type.
  - The two rank-None entries stay (drop on the Dock icon / `open -a` for any file and folders).
  - Routing (`FileOpenRouter`, `OutsideFilePlacement`): files from the system (`AppEnvironment.openSystemItems`) use
    `.ownProject`: a file inside an open project opens there (its window forward, a permanent tab, tree selection);
    any other file opens its own project — the root of its git working tree (nearest `.git` folder or file,
    `EnclosingRepositoryRoot`, found by `FileManagerOpenedFileInspector` without running git), else its folder — even
    when another project window is on screen. Several files are handled in turn, so the second file of a repository
    finds it open and lands in the same project (grouped by project). A working-tree root that is too broad (home
    folder, volume root, `/`) is dropped for the file's folder; a too-broad folder is refused with the banner as before.
    File > Open File… keeps FR-PRJ-11 case 2 (`.currentProject`: an outside file joins the current active project);
    with no project window it now also opens the working tree's root.
  - A file that `selects` (inside its project) is revealed as Reveal in File Tree does: Files tab, ancestors
    expanded, row selected and scrolled into view (`FileTreeViewModel.revealRequest`, read by `FileTreeView`).
  - From the first window on, Kite answers the "open documents" Apple event itself (`KiteAppDelegate` installs the
    handler when `openItems` is set, `OpenDocumentsEvent` reads its file URLs): before, AppKit also handed the event to
    SwiftUI, which brought the Welcome window back behind the project window on a warm open. The launch's own event
    still goes through SwiftUI: with the handler installed in `applicationWillFinishLaunching`, a launch by a file
    opened no window at all. `.handlesExternalEvents(matching: [])`
    on the scenes was tried and rejected: at a cold launch with a file SwiftUI then opened no window at all, so the
    environment never started and the file never opened. Live checks `L2.sfo.reveal` (warm) and `L2.sfo.cold` assert the
    reveal and, with the other `L2.sfo.*` rows, that the Welcome window stays hidden.
  - `DocumentTypesTests` reads the built Info.plist of the test host: no entry ranked Owner or Default, the requested
    types listed as Alternate Editor, and 24 sample names covered by a listed type or extension.
- **Alternatives considered:**
  - Rank Default or Owner: would take `.md`/`.json` from the user's current editor on install. Rejected (never steal
    defaults).
  - Raising the existing `public.data` entry to Alternate: Kite would appear in "Open With" for images, archives and
    every binary. Rejected.
  - An imported `.ts` type: loses to the system's MPEG-2 transport stream declaration. Rejected for the extension claim,
    which also lists Kite for real `.ts` video files (same extension; harmless at Alternate).
  - Running `git rev-parse --show-toplevel` for the root: a process per file and a GitKit dependency for what a `.git`
    lookup answers. Rejected.
  - Joining the current window's active project (case 2) for system opens: a `.json` from Downloads would land in an
    unrelated project. Rejected by the Supervisor.
- **Consequences:** Kite shows in Finder's "Open With" for these types once Launch Services registers the installed
  app (on install or first launch). Nothing changes the user's default handlers. New text types are added to the
  project.yml list and to `DocumentTypesTests.fileNames`.
