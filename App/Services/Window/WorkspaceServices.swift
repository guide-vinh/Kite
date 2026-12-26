import CoreKit
import os

/// Everything a workspace needs from the outside, built once by the composition root (`AppEnvironment`).
struct WorkspaceServices: Sendable {
    let lister: any DirectoryListing
    let watcher: any FileWatcher
    let fileInfo: any FileInfoProviding
    /// Loads and saves the files opened in the editor; also reads their fingerprints for external changes.
    let textFiles: any TextFileServicing
    /// The image decoder and external URL opener of the image and Markdown previews.
    let previews: EditorPreviewServices
    /// Real file icons for the tree, the change rows and the Get Info block.
    let fileIcons: any FileIconProviding
    let settings: any SettingsStore
    /// Create / rename / Trash and the Finder, default app and clipboard adapters of the context menu.
    let fileActions: FileActionServices
    /// Quick Open's index and Find in Files outside a repository.
    let search: SearchServices
    /// Builds the git services from the resolved shell environment (git is located on its `PATH`).
    let makeGitServices: @Sendable (ShellEnvironment) -> GitServices
    /// Whether New AI Session's command-line tool can be started by the user's shell.
    let aiToolLocator: any AIToolLocating
    /// Speaks a commit's success, and New AI Session's notices, to VoiceOver.
    let announcer: any ProjectRailAnnouncing
    /// The Run segment's task detection, problem parsing and path checks (step 47).
    let run: RunServices
    /// The app's logger (`LogCategory.app`).
    let logger: Logger
    /// The terminals' command history (FR-TERM-20); `nil` (the app under test, most tests): nothing is remembered.
    var commandHistory: (any CommandHistoryStore)?
    /// The projects' icons in the rail (looked up again when the project opens and on its file events); `nil` (most
    /// tests): nothing is looked up.
    var projectIcons: ProjectIconStore?
    /// Each terminal tab's Chat (CHATVIEW); `nil` (most tests): no Chat toggle, no pane.
    var chat: WorkspaceChatServices?
    /// Watches the tree's open folders directly, beside `watcher`; `nil` (most tests): only `watcher` reports changes.
    var folderWatcher: (any FolderWatcher)?
}
