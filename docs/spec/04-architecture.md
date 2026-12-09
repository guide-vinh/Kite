# 04 — Architecture (as built, Phase 1)

Spec version 1.0 (Phase 1), 2026-10-29. Describes the code at base commit `e7932a6`. Where this file and the code
disagree, the code wins and this file must be corrected through the change process in [README](README.md).

Related: architecture decision records in [`../decisions/`](../decisions/) and the decision log
[`../DECISIONS.md`](../DECISIONS.md).

## 1. Modules and dependency direction

Rule (CLAUDE.md §2): `App → feature kits → CoreKit`. Kits never import each other; they meet only through CoreKit
protocols. Sources: `project.yml` (target `Kite`), `Packages/*/Package.swift`.

```mermaid
flowchart TD
    App["App target Kite<br/>composition root, views, view models"]
    PK["ProcessKit"]
    GK["GitKit"]
    FSK["FileSystemKit"]
    TK["TerminalKit"]
    EK["EditorKit<br/>NSTextView editor, syntax engine"]
    CK["CoreKit<br/>protocols, models, errors, logging"]
    GKT["GitKitTests"]
    AppT["KiteTests<br/>AppTests folder"]

    App --> PK
    App --> GK
    App --> FSK
    App --> TK
    App --> EK
    App --> CK
    PK --> CK
    GK --> CK
    FSK --> CK
    TK --> CK
    EK --> CK
    GKT -.->|test only| GK
    GKT -.->|test only| PK
    AppT -.->|hosted tests| App
```

| Module | Path | Depends on | Purpose |
|---|---|---|---|
| CoreKit | `Packages/CoreKit` | — (Foundation, `os`) | Service protocols, models, typed errors, `LoggerFactory`, settings key type. Has string catalogs for its errors. |
| ProcessKit | `Packages/ProcessKit` | CoreKit | `FoundationProcessRunner`, login-shell resolution and environment capture, `PathExecutableLocator`. |
| GitKit | `Packages/GitKit` | CoreKit (tests also ProcessKit) | `CLIGitService`, `CLIIgnoreChecker`, porcelain v2 parsers. |
| FileSystemKit | `Packages/FileSystemKit` | CoreKit | `FileManagerDirectoryLister`, `FSEventsFileWatcher`, `FileManagerFileInfoProvider`, `FileManagerFileOperator`, `FileManagerTextFileService` (load / atomic save / fingerprint of text files: encoding, BOM, line endings, permissions, symlinks kept; ADR 0025). |
| TerminalKit | `Packages/TerminalKit` | CoreKit | Kite's own terminal: `KiteTerminalSession`, `KiteTerminalSessionProvider`, `TerminalGridView` (renderer), TerminalCore (parser, screen), the PTY, child reaping; TerminalUI (embeddable SwiftUI layer). |
| App (`Kite`) | `App/` | all of the above | `AppEnvironment` (composition root), view models, SwiftUI/AppKit views, settings stores, app-level services. |
| EditorKit | `Packages/EditorKit` | CoreKit | The code editor without disk I/O (ADR 0025): `CodeEditorView` (`NSViewRepresentable` over `EditorTextView`, an `NSTextView` with `LineNumberGutterView`, current-line band, tab / indent handling, find bar), `EditorBuffer` (text, dirty state, undo), `EditorConfiguration`, `SyntaxPalette`, and the pure syntax engine (`SyntaxLanguage` detection, tokenizers for Swift, JavaScript, TypeScript, JSON, YAML, Markdown, Python, shell, plain text; `SyntaxHighlighter` with per-line states so an edit re-lexes only from the edited line until the state matches again). Has a string catalog (`EditorStrings`). |

Test-only dependency: `GitKitTests` depends on the `ProcessKit` product so integration tests run real git through
`FoundationProcessRunner` / `PathExecutableLocator` (`Packages/GitKit/Package.swift`, comment "Test-only"). The
`GitKit` library target itself depends only on CoreKit.

Build settings that apply to every module: Swift 6 language mode (`swiftLanguageModes: [.v6]`, `SWIFT_VERSION: 6.0`),
`SWIFT_STRICT_CONCURRENCY: complete` (app), `.treatAllWarnings(as: .error)` (packages),
`SWIFT_TREAT_WARNINGS_AS_ERRORS: YES` (app), macOS 14.0 deployment target.

## 2. CoreKit protocols (verbatim)

Every signature below is copied from `Packages/CoreKit/Sources/CoreKit/`. Doc comments are kept where they define
behaviour.

### `ProcessRunner` — `ProcessRunner.swift`
Implemented by `FoundationProcessRunner` (ProcessKit).
```swift
public protocol ProcessRunner: Sendable {
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        standardInput: Data?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult
}

public extension ProcessRunner {
    /// Runs `executable` with stdin set to the null device (`standardInput: nil`).
    func run(
        executable: URL,
        arguments: [String],
        environment: [String: String],
        currentDirectory: URL?,
        timeout: Duration
    ) async throws(ProcessError) -> ProcessResult
}
```
Contract (doc comment): `environment` is passed to the child exactly, not merged; `currentDirectory: nil` inherits the
app's; `standardInput: nil` means the null device; after `timeout` the process is terminated and `.timedOut` thrown;
task cancellation throws `.cancelled`. A non-zero exit is a `ProcessResult`, not an error.

### `ExecutableLocating` — `ExecutableLocating.swift`
Implemented by `PathExecutableLocator` (ProcessKit).
```swift
public protocol ExecutableLocating: Sendable {
    /// Returns the first executable file named `name` on the environment's `PATH`, or `nil`.
    func locate(_ name: String, in environment: ShellEnvironment) -> URL?
}
```

### `ShellEnvironmentProvider` — `ShellEnvironmentProvider.swift`
Implemented by `LoginShellEnvironmentProvider` (ProcessKit).
```swift
public protocol ShellEnvironmentProvider: Sendable {
    /// Never fails: on any problem it returns a fallback environment whose `source` says why.
    func resolve() async -> ShellEnvironment
}
```

### `GitService` — `GitService.swift`
Implemented by `CLIGitService` (GitKit).
```swift
public protocol GitService: Sendable {
    /// The status of the repository containing `folder` (which may be a subdirectory of the repository).
    /// - Throws: `.notARepository` when `folder` is not inside a repository, `.gitNotFound`,
    ///   `.processFailed`, `.commandFailed` or `.parseFailed`.
    func status(at folder: URL) async throws(GitError) -> GitRepositoryStatus
}
```

### `IgnoreChecking` — `IgnoreChecking.swift`
Implemented by `CLIIgnoreChecker` (GitKit).
```swift
public protocol IgnoreChecking: Sendable {
    /// The subset of `paths` (the caller's original `URL` values) that git ignores.
    /// Paths outside `repositoryRoot`, and the root itself, are never part of the result.
    /// Tracked files are never reported, even when they match an ignore pattern.
    func ignoredPaths(_ paths: [URL], repositoryRoot: URL) async throws(GitError) -> Set<URL>
}
```

### `DirectoryListing` — `DirectoryListing.swift`
Implemented by `FileManagerDirectoryLister` (FileSystemKit).
```swift
public protocol DirectoryListing: Sendable {
    /// Lists exactly one level of `directory`. Never recurses, never follows symlinks.
    func children(of directory: URL, options: ListingOptions) async throws(FileSystemError) -> [FileNode]
}
```

### `FileWatcher` — `FileWatcher.swift`
Implemented by `FSEventsFileWatcher` (FileSystemKit).
```swift
public protocol FileWatcher: Sendable {
    /// Starts watching `root` (recursively, file-level). The stream is live when this returns.
    /// Cancelling the consuming task / dropping the stream stops and releases the underlying watch.
    func events(for root: URL, debounce: Duration) throws(FileSystemError) -> AsyncStream<FileChangeEvent>
}
```

### `TextFileServicing` — `TextFileServicing.swift`
Implemented by `FileManagerTextFileService` (FileSystemKit, disk work `@concurrent`; ADR 0025). Used by the editor
(`EditorViewModel`) through `WorkspaceServices.textFiles`.
```swift
public protocol TextFileServicing: Sendable {
    /// Reads `url`, checking its size against `limits` before reading any content.
    func load(_ url: URL, limits: TextFileLimits) async throws(TextFileError) -> TextFileLoadResult
    /// Writes `text` (\n line breaks) atomically in `format`, preserving permissions; returns the new fingerprint.
    /// A missing file throws `notFound` (creating files is not supported).
    func save(_ text: String, to url: URL, format: TextFileFormat) async throws(TextFileError) -> FileFingerprint
    /// `nil` when the file no longer exists.
    func fingerprint(of url: URL) async throws(TextFileError) -> FileFingerprint?
}
```

### `TerminalSession` — `TerminalSession.swift`
Implemented by `KiteTerminalSession` (TerminalKit).
```swift
@MainActor
public protocol TerminalSession: AnyObject {
    var id: UUID { get }
    /// The platform view that renders the session (an `NSView` on macOS). Opaque so CoreKit stays UI-free;
    /// the App casts it with `as? NSView`.
    var view: AnyObject { get }
    /// The current window title (OSC 0/2); initially the shell's name.
    var title: String { get }
    /// `nil` until the shell process has ended.
    var exitStatus: TerminalExitStatus? { get }
    /// Called once, on the main actor, when the process ends (including after `terminate()`).
    var onExit: (@MainActor (TerminalExitStatus) -> Void)? { get set }
    /// Spawns the shell. Calling it again after the first successful call does nothing.
    func start() throws(TerminalError)
    /// Ends the shell. Does nothing before `start()` or after the process has ended.
    func terminate()
}
```

### `TerminalSessionProvider` — `TerminalSessionProvider.swift`
Implemented by `KiteTerminalSessionProvider` (TerminalKit).
```swift
@MainActor
public protocol TerminalSessionProvider {
    /// Returns a session that has not been started yet; call `start()` on it.
    func makeSession(configuration: TerminalConfiguration) -> any TerminalSession
}
```

### `SettingsStore` — `SettingsStore.swift`
Implemented in the App target: `UserDefaultsSettingsStore` and `InMemorySettingsStore` (`App/Settings/`).
```swift
/// Reads never fail: a missing or undecodable value yields `key.defaultValue`.
/// Implementations log failures instead of throwing (never logging the values themselves).
public protocol SettingsStore: Sendable {
    func value<V: Codable & Sendable>(for key: SettingsKey<V>) -> V
    func set<V: Codable & Sendable>(_ value: V, for key: SettingsKey<V>)
}
```

### App-level protocols (not in CoreKit)

Five service protocols are declared in the App target, not in CoreKit (see the note in §9):

| Protocol | File | Implementation | Signature |
|---|---|---|---|
| `FolderPicking` (`@MainActor`) | `App/Services/Projects/FolderPicking.swift` | `OpenPanelFolderPicker` (non-modal `NSOpenPanel.begin`) | `func pickFolder() async -> URL?` |
| `FolderValidating: Sendable` | `App/Services/Projects/FolderValidating.swift` | `FileManagerFolderValidator` (`@concurrent`) | `func validateDirectory(_ url: URL) async throws(ProjectOpenError) -> URL` · `func isExistingDirectory(_ url: URL) async -> Bool` |
| `FileInfoProviding: Sendable` | `App/Services/FileInfoProviding.swift` | `FileManagerFileInfoProvider` (`@concurrent`) | `func info(for url: URL) async throws(FileInfoError) -> FileInfo` |
| `AppAppearanceApplying` (`@MainActor`) | `App/Services/Settings/AppAppearanceApplying.swift` | `AppKitAppearanceApplier` (sets `NSApplication.shared.appearance`); `InertAppearanceApplier` under `KITE_UNDER_TEST` | `func apply(_ preference: AppearancePreference)` |
| `MonospacedFontListing` (`@MainActor`) | `App/Services/Settings/MonospacedFontListing.swift` | `FontManagerMonospacedFontLister` (`NSFontManager` families whose regular face is fixed-pitch) | `func monospacedFamilies() -> [TerminalFontFamily]` |

## 3. Main CoreKit models

All are `public`, `Sendable`, `Equatable` value types unless noted.

| Type | Kind | Content |
|---|---|---|
| `ShellEnvironment` | struct | `shell: URL?` (nil only when no usable shell), `variables: [String: String]`, `source: ShellEnvironmentSource`. |
| `ShellEnvironmentSource` | enum | `.loginShell` · `.fallback(ShellEnvironmentFallbackReason)`. |
| `ShellEnvironmentFallbackReason` | enum | `.noUsableShell` · `.processFailed(ProcessError)` · `.unsuccessfulExit(ProcessExitStatus)` · `.markerMissing` · `.unparsableOutput`. |
| `ProcessResult` | struct | `status: ProcessExitStatus`, `standardOutput: Data`, `standardError: Data`, `succeeded` (only `.exited(0)`). |
| `ProcessExitStatus` | enum | `.exited(Int32)` · `.signaled(Int32)`. |
| `FileNode` | struct (+`Hashable`, `Identifiable` by `url`) | `url`, `name`, `isDirectory`, `isHidden`, `isSymlink`, `isPackage`; `isExpandable = isDirectory && !isPackage && !isSymlink`. |
| `ListingOptions` | struct | `includeHidden: Bool` (default `false`). |
| `FileChangeEvent` | struct | `directories: Set<URL>`, `gitMetadataChanged: Bool`, `requiresRescan: Bool`. |
| `GitRepositoryStatus` | struct | `root: URL`, `status: GitStatus`, `operation: GitOperation`. |
| `GitStatus` | struct | `branch: GitBranchInfo?`, `changes: [GitFileChange]`; computed groups `staged`, `unstaged`, `untracked`, `conflicted` (`GitStatus+Groups.swift`). |
| `GitBranchInfo` | struct | `head: GitHead`, `upstream: String?`, `aheadBehind: GitAheadBehind?`. |
| `GitHead` | enum | `.branch(name:oid:)` · `.detached(oid:)` · `.unborn(name:)`. |
| `GitOperation` | enum | `.none` · `.merging` · `.rebasing`. |
| `GitFileChange` | struct | `path`, `originalPath?`, `indexStatus`, `worktreeStatus` (`GitFileStatus`), `kind` (`GitChangeKind`), `isSubmodule`. |
| `GitFileStatus` | enum | `unmodified, modified, typeChanged, added, deleted, renamed, copied, updatedButUnmerged, untracked, ignored`. |
| `GitChangeKind` | enum | `ordinary, renamedOrCopied, unmerged, untracked, ignored`. |
| `TerminalConfiguration` | struct | `workingDirectory`, `shellEnvironment`, `fontName`, `fontSize`, `environmentOverrides` (default `[:]`). |
| `TerminalExitStatus` | enum | `.exited(Int32)` · `.signaled(Int32)` · `.unknown`. |
| `TextEncodingKind` | enum | `utf8`, `utf16LittleEndian`, `utf16BigEndian`. |
| `LineEnding` | enum | `lf`, `crlf`, `cr`, `mixed` (a file without a line break is `lf`; `mixed` text is kept and saved as is). |
| `TextFileFormat` | struct | `encoding`, `hasByteOrderMark`, `lineEnding`. |
| `FileFingerprint` | struct | `modificationDate: Date?`, `size: Int64`, `fileIdentifier: UInt64?`: tells "changed on disk" from "unchanged". |
| `TextFileLimits` | struct | `maxEditableSize`, `maxLoadableSize` (the App passes `Limits.textFiles`: 2 MiB / 20 MiB). |
| `TextDocumentSnapshot` | struct | `url`, `text` (`\n` breaks unless `mixed`, BOM removed), `format`, `fingerprint`, `isReadOnly`, `readOnlyReason` (`ReadOnlyReason`: `tooLargeToEdit` · `notWritable`). |
| `TextFileLoadResult` | enum | `.text(TextDocumentSnapshot)` · `.binary(size:)` · `.tooLarge(size:)`. |
| `SettingsKey<Value: Codable & Sendable>` | struct (`Sendable`) | `name: String`, `defaultValue: Value`. |
| `LogCategory` | struct (`Sendable`, `Hashable`) | `name: String`. |
| `LoggerFactory` | struct (`Sendable`) | `subsystem`; `logger(for: LogCategory) -> Logger`. |

Typed errors in CoreKit (all `Error, LocalizedError, Equatable, Sendable`): `ProcessError`, `GitError`,
`FileSystemError`, `TerminalError`, `TextFileError` (`notFound`, `unreadable`, `isDirectory`, `writeFailed`,
`cannotEncode`, `permissionDenied`, each with the path; table `TextFileErrors`). Their cases and messages are catalogued in [02-functional](02-functional.md)
(area ERR).

## 4. Composition root

`App/Composition/AppEnvironment.swift` — `@MainActor final class AppEnvironment`, created once as `@State` in
`App/KiteApp.swift`. It is the only place that builds services. `KiteApp` declares three scenes (the third is
the `Settings` scene, see "Theming and the Settings window" below): the Welcome
`Window` (`AppEnvironment.welcomeWindowID = "welcome"`, root `RootView`) and the project windows,
`WindowGroup(id: AppEnvironment.projectWindowID, for: ProjectWindowID.self)` (`projectWindowID = "project"`, root
`ProjectWindowView`, value = the window's id). A project window holds the projects `ProjectWindowsModel` lists for its
id (rail order, one active); a project is never in two windows (until step 42c: one window per project, value = the
project's URL). Every window's `.task` calls `environment.start()` (single-flight). Every open goes through
`ProjectWindowRouter.place` (Settings → General → "Open projects in": the current window by default, or a new
window; a project already open is activated in its window); `ProjectWindowPresenter` opens the windows it asks for
(`openWindow(id:value:)` focuses an already open window instead of creating a second one). Each workspace's
background work runs from its window's claim until it closes (`WorkspaceViewModel.startForLifetime()`), not per
view appearance.

### Built once per app run (in `AppEnvironment.init`)

| What | Built from | Notes |
|---|---|---|
| `appName` | `CFBundleDisplayName`, then `kCFBundleNameKey`, then process name | |
| `LoggerFactory` | subsystem = `bundle.bundleIdentifier ?? processName` | |
| `settingsStore` | `InMemorySettingsStore` when `KITE_UNDER_TEST=1` (`LaunchEnvironment`), else `UserDefaultsSettingsStore(defaults: UserDefaults.standard)` | The only `UserDefaults.standard` use. |
| `FoundationProcessRunner` | logger `.processKit` | Shared by the shell loader and git. |
| `shellEnvironmentLoader` | `ShellEnvironmentLoader(provider: LoginShellEnvironmentProvider(runner, LoginShellResolver(environment: processEnvironment, accountShellPath:), baseEnvironment: processEnvironment, logger))` | Resolution happens in `start()`, not in `init`, so tests constructing `AppEnvironment` never spawn a shell. |
| `WorkspaceServices` | `FileManagerDirectoryLister`, `FSEventsFileWatcher`, `FileManagerFileInfoProvider`, the settings store, the app logger, and a `makeGitServices` closure | `PathExecutableLocator` is created here and captured by the closure. |
| `KiteTerminalSessionProvider` | logger factory, foreground inspector, Kite options and input behaviour from the settings store, link router, scrollback length | OSC 52 clipboard writes are never applied (the emulator's policy is deny). |
| `FileManagerTextFileService` | logger factory | In `WorkspaceServices.textFiles`; every workspace's editor loads and saves through it. |
| `terminationGuard` (`TerminationGuard`) | `{ registry.openWorkspaces }` | Handed to `KiteAppDelegate` (`NSApplicationDelegateAdaptor`): on quit, each window with unsaved changes asks Save / Don't Save / Cancel (`.terminateLater`). |
| `projectPicker` (`ProjectPickerViewModel`) | store, `OpenPanelFolderPicker`, `FileManagerFolderValidator`, app name, logger, `FileIconStore`, `restoresOpenProjects: !isUnderTest` | Validates folders and keeps recents; builds no workspace. |
| `workspaces` (`WorkspaceRegistry`) | store, logger, and the workspace factory closure | One workspace per canonical project URL; persists the open list (`projects.open`) on every open/close. |
| `appearanceSettings` (`AppearanceSettingsViewModel`) | store, `AppKitAppearanceApplier` (`InertAppearanceApplier` under tests) | Shared by every window, terminal panel and the Settings window. |
| `generalSettings`, `terminalSettings` | store; `appearanceSettings` + `FontManagerMonospacedFontLister` | The Settings window's General and Terminal tabs. |

### Theming and the Settings window (step 13)

- **Theme data = asset colours (ADR 0024).** Each `ThemeID` is a namespaced folder `Themes/<Namespace>/` in
  `Assets.xcassets` (one colorset per themed token, "any" + "dark"), generated from `docs/design/themes/themes.json`
  by `scripts/generate-theme-assets.py` (`make themes`). Shared tokens stay at the root; lookup
  (`KiteTheme.nsColor(_:theme:)`) is the theme namespace first, then the root for shared tokens. The root
  `AccentColor` (Kite Sky) stays the global accent of `project.yml`.
- **One settings model.** `AppearanceSettingsViewModel` (`@MainActor @Observable`) is built once in
  `AppEnvironment` and holds `appTheme`, `appearance`, `terminalTheme`, `terminalFontName`, `terminalFontSize`
  (read at init, written through to the store, size clamped). Every window root, every `TerminalTabsViewModel` and
  the Settings window share this instance; that is how one change reaches all of them. `GeneralSettingsViewModel`
  (file tree defaults) and `TerminalSettingsViewModel` (over the shared model, plus the injected
  `MonospacedFontListing`) are also built once, for the Settings window.
- **Palette through the environment.** `Palette` is a value (`theme: ThemeID`, colours as instance properties).
  Each window root applies `.appTheme(settings)` (`AppThemeModifier`): `.environment(\.palette, Palette(theme:
  settings.appTheme))` and `.tint(palette.accent)`. Views read `@Environment(\.palette)`. A theme change re-renders
  the dependent views in place; view identity is unchanged, so terminal views are never recreated.
- **Terminals.** Each `TerminalTabsViewModel` observes the shared model and re-applies
  `KiteTheme.terminalTheme(for: effectiveTerminalTheme, appearance:)` and the font to its sessions
  (`TerminalSession.apply(theme:)`, `apply(fontName:size:)`). The panel surround takes the terminal theme's
  `TerminalBackground`.
- **Appearance.** `AppAppearanceApplying` sets `NSApp.appearance` at launch and on every change.
- **Settings scene.** `KiteApp` declares `Settings { SettingsView(general:terminal:).appTheme(...) }`; ⌘, and the
  menu item come from SwiftUI. Strings: table `Settings` (EN + VI); theme names: table `Themes`.

### Built per workspace (each opened project)

| What | When |
|---|---|
| `WorkspaceViewModel` | `WorkspaceRegistry.workspace(for:)` when a project window has validated its URL; an already open URL gets its existing workspace. Closed by `WorkspaceRegistry.close(_:)` when that window closes (`NSWindow.willCloseNotification`); other windows are untouched. |
| `WorkspaceLayoutViewModel` | Inside the factory closure: each window has its own (pane sizes read from the app-wide settings when created). |
| `TerminalTabsViewModel` | Inside the factory closure, with the shared loader, session provider, store and `project.url`. |
| `FileTreeViewModel`, `GitPanelViewModel`, `FileDetailViewModel`, `WorkspaceErrorReporter` | In `WorkspaceViewModel.init`. |
| `EditorTabsViewModel`, `UnsavedChangesPrompter` | In `WorkspaceViewModel.init`, with `services.textFiles`, the settings store, `FileDetailViewModel` and the error reporter. `EditorTabsViewModel` (extensions `+Closing`, `+Restore`, `+FileEvents`, `+Navigation`; ADR 0026) owns the ordered `EditorTab`s and `activeTabID`; `WorkspaceViewModel.select(_:)` opens a selection in the preview tab, and `WorkspaceViewModel+EditorTabs` connects the file actions (rename → every tab at or under the item follows via `MovedURL`; before a trash one Save / Don't Save / Cancel question for the dirty tabs under it; after it those tabs show "deleted on disk"). FS events and app activation fan out to every tab. Tabs are restored per project from `AppSettings.editorOpenTabs` in `start()` (only the active tab loaded). The window's close button goes through `WindowCloseGuard` (an `NSWindowDelegate` proxy installed by `ProjectWindowObserverView`); ⌘W goes through `CloseCommandRouter` (terminal tab / editor tab / window). |
| `EditorTab` → `EditorViewModel` | `EditorTabsViewModel` creates one `EditorViewModel` per tab when the tab opens (or, for a restored tab, creates it at restore and loads it on first activation). Each tab's editor owns its document (buffer + undo), notices, save, disk-change banner and load generation; closing the tab drops it. The pane (`EditorPaneView`, keyed `.id(tab.id)`) builds `EditorConfiguration` with `EditorPaletteMapping.palette(theme: palette.theme, colorScheme:)`. |
| `EditorViewState` (EditorKit) | Kept in each `EditorBuffer` (`viewState`): `EditorController` stores the selection and scroll origin when it leaves the buffer (another buffer, `detach`) and restores them, clamped, when it attaches. `EditorBuffer.requestSelection(_:)` / `requestFocus()` (open at a position, tab focus) are applied now or on attach. |
| `GitServices` (`CLIGitService` + `CLIIgnoreChecker`) | Once the shell environment is ready (`WorkspaceViewModel.connectGit()` calls `services.makeGitServices(environment)`), because git is located on the resolved `PATH`. |
| File watch stream | `WorkspaceViewModel.start()` calls `watcher.events(for: project.url, debounce: Timing.fileEventDebounce)`. |

## 5. Sequences

### 5.1 Startup and shell environment resolution

```mermaid
sequenceDiagram
    autonumber
    participant App as KiteApp
    participant Env as AppEnvironment
    participant Root as RootView
    participant Picker as ProjectPickerViewModel
    participant Loader as ShellEnvironmentLoader
    participant Prov as LoginShellEnvironmentProvider
    participant Res as LoginShellResolver
    participant Run as FoundationProcessRunner

    App->>Env: init - builds services and view models, no process spawned
    App->>Root: show the Welcome Window
    Root->>Picker: task projectsToRestore
    Picker->>Picker: read projects.open captured at init, or once migrate legacy projects.lastOpened into it
    Picker->>Picker: keep those that are still directories, rewrite projects.open without the missing ones
    Root->>Root: ProjectWindowPresenter.present urls - one project window each, dismiss Welcome if any opened
    Note over Root: under tests (KITE_UNDER_TEST=1) the list is empty and Welcome stays
    Root->>Picker: WelcomeView task refreshAvailability of recents
    App->>Env: window task start
    Env->>Loader: load - state is loading
    Loader->>Prov: resolve, asked exactly once
    Prov->>Res: resolve shell from SHELL, else account shell via getpwuid
    alt no usable shell
        Prov-->>Loader: fallback noUsableShell, shell nil, app environment
    else shell found
        Prov->>Run: run shell -l -i -c marker plus env -0, timeout 10 s
        alt exit 0 and marker and entries parsed
            Prov-->>Loader: loginShell environment
        else launch failure, timeout, bad exit, marker missing, unparsable
            Prov-->>Loader: fallback with reason, app environment
        end
    end
    Loader->>Loader: state is ready
    Note over Loader: Observed by TerminalTabsViewModel and awaited by WorkspaceViewModel.connectGit
```

Facts behind the diagram: `ProcessKitTiming.loginShellEnvironmentTimeout = .seconds(10)`; arguments
`["-l", "-i", "-c"]`; the capture command prints `LoginShellEnvironmentProvider.environmentMarker` then runs
`env -0`; on fallback only the shell path and reason are logged (`LoginShellEnvironmentProvider.fallback`).
`ShellEnvironmentLoader.load()` is idempotent: concurrent callers await the same task.

### 5.2 Open project

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant Cmd as ProjectCommands, rail, WelcomeView or SystemFolderOpener
    participant Picker as ProjectPickerViewModel
    participant Panel as OpenPanelFolderPicker
    participant Val as FileManagerFolderValidator
    participant Store as SettingsStore
    participant Pres as ProjectWindowPresenter
    participant Router as ProjectWindowRouter
    participant Win as ProjectWindowsModel
    participant PW as ProjectWindowView
    participant Reg as WorkspaceRegistry
    participant WS as WorkspaceViewModel

    User->>Cmd: Open Folder with Cmd-O, a recent project, or a folder from the Dock or open -a
    opt Dock or open -a
        Cmd->>Win: restoreIfNeeded - wait for the launch restore first
    end
    Cmd->>Picker: openFolderFromPicker, openRecent or open, reportingTo the current project's error reporter or nil
    opt Open Folder
        Picker->>Panel: pickFolder, non-modal NSOpenPanel
        Panel-->>Picker: URL, or nil when cancelled - nothing changes
    end
    Picker->>Val: validateDirectory
    alt invalid
        Val-->>Picker: ProjectOpenError notFound or notADirectory
        Picker->>Picker: error goes to the reporting project window, or to the Welcome banner, nothing else changes
    else valid
        Val-->>Picker: canonical URL
        Picker->>Store: set projects.recent
        Picker-->>Cmd: project
        Cmd->>Pres: present project
        Pres->>Router: place canonical URL
        alt already in a window
            Router->>Win: activate it in that window
        else Open projects in = current window and a current window exists
            Router->>Win: add it to the current window as its active project
        else new window, or no project window
            Router->>Win: makeWindow - a new ProjectWindowID record
        end
        Win->>Store: set projects.windows and projects.open
        Router-->>Pres: shown - window brought forward, or openWindow ProjectWindowID
        Pres->>PW: WindowGroup value = ProjectWindowID, dismiss Welcome
        PW->>Win: claim the id - a second view or an unknown id closes
        PW->>Picker: project forWindow url - validate each project of the window
        PW->>Reg: claimWorkspace - existing or new, rail order
        Reg->>WS: built by the factory closure, startForLifetime once
        PW->>WS: show the active project's views, rebuilt on switch, workspaces kept
    end
    Note over PW,Reg: Window close: windowClosed forgets the record, Reg.close ends the workspaces of all its projects, if no project window remains, Welcome reopens
    Note over PW,Reg: Close Project on one of several: ProjectWindowCoordinator asks that project alone, removeProject, Reg.close url, the window shows the next project
    Note over PW,Reg: App quit (willTerminateNotification): Reg and Win prepareForTermination, every workspace closes, projects.windows is kept
```

### 5.3 File system event to tree and git refresh

```mermaid
sequenceDiagram
    autonumber
    participant FSE as FSEvents stream
    participant WSess as WatchSession
    participant WS as WorkspaceViewModel
    participant Git as GitPanelViewModel
    participant GSvc as CLIGitService
    participant Tree as FileTreeViewModel
    participant Lister as FileManagerDirectoryLister
    participant Ign as CLIIgnoreChecker

    FSE->>WSess: raw file events, stream latency 50 ms
    WSess->>WSess: coalesce paths, trailing debounce 200 ms, at most 800 ms after the first raw event
    WSess-->>WS: FileChangeEvent directories, gitMetadataChanged, requiresRescan
    WS->>Git: requestRefresh, on every event
    alt a refresh is in flight
        Git->>Git: mark one follow-up refresh
    else idle
        Git->>GSvc: status at project root
        GSvc-->>Git: GitRepositoryStatus or GitError
        Git->>Git: state ready, notARepository or unavailable
    end
    WS->>Tree: handle event
    alt requiresRescan
        Tree->>Lister: list every loaded folder again
    else
        Tree->>Lister: list only loaded folders named in directories
    end
    opt Respect .gitignore on and a repository is known
        Tree->>Ign: ignoredPaths of the listed children
    end
    Tree->>Tree: apply newest result per folder, rebuild visible rows
```

Notes: the watcher debounce passed by the App is `Timing.fileEventDebounce = .milliseconds(200)`;
FileSystemKit's own constants are in `FileSystemTiming` (`streamLatency` 50 ms, `maxCoalescingDelay` 800 ms).
`FileChangeEvent.gitMetadataChanged` is not read by the App: the git panel refreshes on every event
(`WorkspaceViewModel.handle(_:)`). The git panel also refreshes when the app becomes active
(`NSApplication.didBecomeActiveNotification`). When the repository root changes, `GitPanelViewModel` calls
`onRepositoryRootChange`, and the workspace passes a `TreeRepositoryContext` (or `nil`) to the tree.

### 5.4 New terminal tab

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant Cmd as TerminalCommands or tab bar
    participant Tabs as TerminalTabsViewModel
    participant Fac as TerminalConfigurationFactory
    participant Prov as KiteTerminalSessionProvider
    participant Sess as KiteTerminalSession
    participant Tab as TerminalTab

    User->>Cmd: Cmd-T or the plus button
    Cmd->>Tabs: newTab, enabled only when canCreateTab
    Tabs->>Tab: create, append, select
    alt environment shell is nil
        Tabs->>Tab: fail with start noUsableShell
    else
        Tabs->>Fac: configuration for environment - font from Settings, project root
        Tabs->>Prov: makeSession configuration
        Prov-->>Tabs: session, not started
        alt view is not an NSView
            Tabs->>Tab: fail with unsupportedView
        else
            Tabs->>Sess: set onExit to forward to the tab
            Tabs->>Tab: attach session and view
            Tabs->>Sess: start - login shell, argv0 with dash prefix, cwd project root
            alt start throws TerminalError
                Tabs->>Tab: fail with start error
            end
        end
    end
    Note over Sess,Tab: When the shell ends, onExit fires once and the tab shows the exit bar with Restart
```

The first tab is opened by `TerminalTabsViewModel.activate()` (the panel's `.task`) as soon as the environment is
ready, exactly once per workspace.

## 6. Threading and concurrency model

Strict concurrency is `complete`; Swift 6 mode everywhere.

| Isolation | Types |
|---|---|
| `@MainActor` (class, `@Observable`) | All view models: `ProjectPickerViewModel`, `WorkspaceViewModel`, `WorkspaceLayoutViewModel`, `FileTreeViewModel`, `GitPanelViewModel`, `FileDetailViewModel`, `TerminalTabsViewModel`, `TerminalTab`, `WorkspaceErrorReporter`; also `ShellEnvironmentLoader`, `AppEnvironment` (not observable). |
| `@MainActor` (other) | Protocols `TerminalSession`, `TerminalSessionProvider`, `FolderPicking`; `KiteTerminalSession` (`@Observable`), `KiteTerminalSessionProvider`, `WorkspaceLinkOpener`, `OpenPanelFolderPicker`, `TerminalConfigurationFactory`. |
| `actor` | `WatchSession` (FileSystemKit) — owns one FSEvents stream, debounce and coalescing. |
| `Sendable` struct services | `FoundationProcessRunner`, `LoginShellEnvironmentProvider`, `LoginShellResolver`, `PathExecutableLocator`, `CLIGitService`, `CLIIgnoreChecker`, `GitCommandRunner`, `FileManagerDirectoryLister`, `FSEventsFileWatcher`, `ChildProcessReaper`, `FileManagerFileInfoProvider`, `FileManagerFolderValidator`, `WorkspaceServices`, `GitServices`. |
| `Sendable` final classes | `ProcessExitMonitor`, `StandardInputFeeder`, `AsyncOneShot` (ProcessKit, mutable state behind `OSAllocatedUnfairLock`), `RawEventSink` (FileSystemKit, immutable), `InMemorySettingsStore` (App, `OSAllocatedUnfairLock`). `UserDefaultsSettingsStore` is `@unchecked Sendable` (justified in its doc comment: `UserDefaults` is documented thread-safe). |

Where `async` crosses actors:
- View models (main actor) `await` `Sendable` services; disk work runs off the main actor via `@concurrent`
  (`FileManagerDirectoryLister.children`, `FileManagerFileInfoProvider`, `FileManagerFolderValidator`).
- `FoundationProcessRunner` never waits synchronously: exit is bridged from `Process.terminationHandler` to
  continuations (`ProcessExitMonitor`); timeouts send SIGTERM, then SIGKILL after
  `ProcessKitTiming.terminationGracePeriod` (2 s).
- FSEvents callbacks arrive on a private `DispatchSerialQueue`, are pushed into an `AsyncStream`, then into the
  `WatchSession` actor; the App consumes the resulting `AsyncStream<FileChangeEvent>` inside
  `WorkspaceViewModel.start()`'s task group.
- `KiteTerminalSession.terminate()` hands reaping to `ChildProcessReaper` through its PTY session lifecycle
  (`PTYSessionLifecycle`; SIGKILL after `TerminalKitTiming.terminationGracePeriod`, 2 s).
- Stale results are discarded by generation counters (`FileTreeViewModel.generations`,
  `FileDetailViewModel.generation`), and git refreshes are coalesced to one in flight plus one follow-up
  (`GitPanelViewModel`).
- `TerminalTabsViewModel.waitForEnvironment()` uses `withObservationTracking` on `ShellEnvironmentLoader.state`.

## 7. Logging

Subsystem: `bundle.bundleIdentifier` (`com.kite.app` from `project.yml`), falling back to the process name;
set once in `AppEnvironment.init` via `LoggerFactory(subsystem:)`. Each kit declares one category.

| Category (`LogCategory`) | Name | Declared in |
|---|---|---|
| `.processKit` | `ProcessKit` | `Packages/ProcessKit/Sources/ProcessKit/ProcessKitLogCategory.swift` |
| `.gitKit` | `GitKit` | `Packages/GitKit/Sources/GitKit/GitKitLogCategory.swift` |
| `.fileSystemKit` | `FileSystemKit` | `Packages/FileSystemKit/Sources/FileSystemKit/FileSystemKitLogCategory.swift` |
| `.terminalKit` | `TerminalKit` | `Packages/TerminalKit/Sources/TerminalKit/TerminalKitLogCategory.swift` |
| `.app` | `App` | `App/Settings/AppLogCategory.swift` |

CoreKit declares no category of its own (it has no logging call sites; it provides `LogCategory` and
`LoggerFactory`). Paths are logged with `privacy: .private`; environment values, file contents and git output are not
logged (doc comments in `GitCommandRunner`, `LoginShellEnvironmentProvider`, `UserDefaultsSettingsStore`).

## 8. Constants enums

| Enum | File | Contents (summary) |
|---|---|---|
| `Layout` | `App/Constants/Layout.swift` | Window min/default size, pane default/min/max sizes, holding priorities, terminal tab bar metrics, welcome screen, banner, sidebar/tree/git row spacing, file detail metrics, default terminal font size (13). |
| `Timing` | `App/Constants/Timing.swift` | `layoutSaveDebounce` 500 ms, `fileEventDebounce` 200 ms. |
| `Limits` | `App/Constants/Limits.swift` | `maxRecentProjects` 10, `shortObjectIDLength` 7, terminal font size 8–36 (step 0.5), theme grid columns 3. |
| `SymbolName` | `App/Constants/SymbolName.swift` | SF Symbol identifiers used by views. |
| `LaunchEnvironment` | `App/Constants/LaunchEnvironment.swift` | `underTestKey = "KITE_UNDER_TEST"`, `enabledValue = "1"`. |
| `AppSettings` | `App/Settings/AppSettings.swift` | Every typed `SettingsKey` and default (listed in [02-functional](02-functional.md), area SET). |
| `ShortcutRegistry` | `App/Shortcuts/ShortcutRegistry.swift` | Every keyboard shortcut (area KEY). |
| `ProcessKitTiming` | `Packages/ProcessKit/Sources/ProcessKit/ProcessKitTiming.swift` | `loginShellEnvironmentTimeout` 10 s, `terminationGracePeriod` 2 s. |
| `GitKitTiming` | `Packages/GitKit/Sources/GitKit/GitKitTiming.swift` | `statusTimeout` 30 s, `repositoryProbeTimeout` 10 s, `checkIgnoreTimeout` 30 s. |
| `GitKitLimits` | `Packages/GitKit/Sources/GitKit/GitKitLimits.swift` | `checkIgnoreMaxPathsPerBatch` 1000, `checkIgnoreMaxInputBytesPerBatch` 256 KiB. |
| `FileSystemTiming` | `Packages/FileSystemKit/Sources/FileSystemKit/FileSystemTiming.swift` | `defaultDebounce` 200 ms, `streamLatency` 50 ms, `maxCoalescingDelay` 800 ms. |
| `TerminalKitTiming` | `Packages/TerminalKit/Sources/TerminalKit/TerminalKitTiming.swift` | `terminationGracePeriod` 2 s (internal). |
| `TerminalKitDefaults` | `Packages/TerminalKit/Sources/TerminalKit/TerminalKitDefaults.swift` | `TERM=xterm-256color`, `COLORTERM=truecolor`, locale suffix/fallbacks, login argv0 prefix `-`. |
| `GitEnvironment` | `Packages/GitKit/Sources/GitKit/GitEnvironment.swift` | `GIT_TERMINAL_PROMPT=0`, `LC_ALL=C`, `GIT_OPTIONAL_LOCKS=0` (read-only), removed repository-redirecting `GIT_*` variables. |

There is no `Limits.maxEditableFileSize`: the editor (CLAUDE.md §7) is not built in Phase 1.

## 9. Deviations from CLAUDE.md noticed while writing this file

Recorded here for traceability; they are not fixed by this spec.

| Observation | Evidence | Rule |
|---|---|---|
| Five service protocols live in the App target, not CoreKit. | `App/Services/Projects/FolderPicking.swift`, `FolderValidating.swift`, `FileInfoProviding.swift`, `AppAppearanceApplying.swift`, `MonospacedFontListing.swift` (both AppKit-bound) | §3 "Every service is defined as a protocol in CoreKit". |
| `SettingsStore` is implemented in the App target, not in a kit. | `App/Settings/UserDefaultsSettingsStore.swift`, `InMemorySettingsStore.swift` | §3 "implemented in its kit". |
| `FileChangeEvent.gitMetadataChanged` is produced but never read; git refreshes on every event. | `grep gitMetadataChanged App` → no hit; `WorkspaceViewModel.handle(_:)` | Not a rule violation; extra `git status` runs. |
| Unused view and string keys remain. | `App/Views/EmptyPaneView.swift` has no call site; `SymbolName.sidebar`, `workspace.sidebar.empty`, `workspace.sidebar.title` unused (DECISIONS.md 2026-10-29 "Step 7b", Step 8 clean-ups) | §9.5 (no placeholders) — scheduled for Step 8. |
| Changes tab count uses `String(format:)` (not locale-aware number formatting). | `WorkspaceViewModel.changesTabTitle` | DECISIONS.md Step 8 clean-up item. |
| After the window is closed and reopened, file watching is likely not restarted (code reading, not verified live). | `WorkspaceViewModel.start()` is guarded by `didStart`; the watch stream ends when `WorkspaceView`'s `.task` is cancelled; 7c accepts closing the window while the app runs (`docs/slp/reports/07c-terminal-ui.md`, "Window closed but app running"); 07b review finding 3 assumed the view never reappears. | §7 live tree updates. |
