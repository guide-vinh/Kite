import CoreKit
import os

/// Everything a workspace needs from the outside, built once by the composition root (`AppEnvironment`).
struct WorkspaceServices: Sendable {
    let lister: any DirectoryListing
    let watcher: any FileWatcher
    let fileInfo: any FileInfoProviding
    let settings: any SettingsStore
    /// Builds the git services from the resolved shell environment (git is located on its `PATH`).
    let makeGitServices: @Sendable (ShellEnvironment) -> GitServices
    /// The app's logger (`LogCategory.app`).
    let logger: Logger
}
