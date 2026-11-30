# The project rail shows a project's own app icon, found in a fixed list of local places
- **Date:** 2026-11-30
- **Author:** Supervisor (PO full authority 2026-11-24), brief RAILICON; recorded by the RAILICON Peer

- **Context:** The PO asked that the rail show a project's app icon instead of its initials when the folder has one
  (brief `railicon-brief.md`). CLAUDE.md §3 (service protocol in CoreKit, injected), §6 (no network, safe reads) and §7
  (launch and 50k-file budgets) bound how.
- **Decision:**
  - `ProjectIconProviding` (CoreKit) with `FileManagerProjectIconProvider` (FileSystemKit), built once in
    `AppEnvironment+ProjectIcons` and held by `ProjectIconStore` (App, `@MainActor @Observable`, LRU of
    `Limits.projectIconCacheSize`). Avatars read it from `\.projectIcons` and fall back to the initials.
  - Search order, as data in `ProjectIconLocations.standard`; the first file that decodes wins:
    1. the `AppIcon.appiconset` (else another `*.appiconset`) of the shallowest `*.xcassets` at most 3 levels down
       (`Contents.json` lists the files; the smallest one at least twice the decode size first, then largest first);
    2. `*.icns` in the root or one level down (including `build/`, electron-builder's place);
    3. `apple-touch-icon.png`, `icon.svg`, `favicon.svg`, `icon.png`, `favicon.png`, `favicon.ico` in the root,
       `public/`, `static/`, `app/`, `src/app/`;
    4. `android/app/src/main/res/mipmap-*/ic_launcher.png`, densest first;
    5. `icon.png`, `logo.svg`, `logo.png` in the root or `assets/` (Expo, Electron).
    Changes from the brief, after checking real repository layouts: largest-first web names (a touch icon or vector
    before a 16 px `.ico`), `assets/` added to step 5, and in step 1 the smallest sufficient image instead of always
    the largest (less to decode, same result after scaling).
  - Icon Composer `*.icon` is skipped: it is layered (`icon.json` plus layers with fills and glass effects), and a
    faithful flattening is not simple. Such projects keep their initials unless they also have one of the above.
  - Bounds: at most `FileSystemLimits.projectIconMaxFoldersListed` (256) folders listed per lookup; hidden, dependency
    and build folders and bundles are not entered; symbolic-link folders are not followed; a candidate whose real path
    is outside the project's real path is skipped; file size ≤ 2 MiB and ≤ 4096×4096 pixels from the header
    (`Limits.projectIcons`). `Contents.json` names with `/` or `..` are dropped. Nothing is fetched and no project
    code runs; SVG is drawn by AppKit, everything else by ImageIO (the largest frame of an `.ico`/`.icns`).
  - Decoding: at twice the 96 px target, transparent margins trimmed (alpha ≥ 128, so a macOS icon's shadow goes),
    scaled to at most 96 px. Off the main actor (`@concurrent`).
  - Refresh: on project open (`WorkspaceViewModel` run) and on its file events that touch an icon place
    (`ProjectIconRelevance`: the root and folders less than 3 levels down, anything in a catalog or the Android
    resources), debounced by `Timing.projectIconRefreshDebounce` (1 s). No polling.
  - Look: the icon fills the avatar's rounded square, clipped with the same radius and badge cut-outs, aspect-fit on
    a white plate (`Palette.projectIconPlate`, `alternateSelectedControlTextColor`). A theme surface was tried first
    and hid a dark transparent logo in dark mode.
  - Setting: Settings > General > Projects, "Show project icons in the rail" (`projectRail.showsProjectIcons`, on).
- **Alternatives considered:** walking the whole tree for icon-like files (rejected: unbounded, 50k-file budget);
  reading the built app's icon from DerivedData (rejected: outside the project, may be stale); a new themed colour
  token for the plate (rejected for now: six themes × two modes for one white value).
- **Consequences:** A user-picked icon per project is a possible follow-up (not built); the user's avatar colour still
  applies when there is no icon. Monorepos whose app sits deeper than 3 levels keep their initials. A logo trimmed to
  its edges can lose a little at the rounded corners.
