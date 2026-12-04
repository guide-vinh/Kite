import Foundation

/// A file to open, checked on disk (`OpenedFileInspecting`): its canonical URL (standardized, symbolic links
/// resolved, as project folders are stored), its folder in the same form, whether that folder is too broad to
/// become a project of its own (`ProjectFolderBreadth`), and the root of the git working tree holding it
/// (`EnclosingRepositoryRoot`; `nil` outside one, or when that root is itself too broad).
struct OpenedFile: Sendable, Equatable {
    let url: URL
    let folder: URL
    let isFolderTooBroad: Bool
    var repositoryRoot: URL?

    /// The folder that opens as a project for a file from the system that no open project holds: its working tree's
    /// root, else its own folder (ADR 2026-12-04-document-types).
    var projectFolder: URL {
        repositoryRoot ?? folder
    }

    /// Whether `projectFolder` is too broad to open (a working tree's root never is: a broad one is dropped).
    var isProjectFolderTooBroad: Bool {
        repositoryRoot == nil && isFolderTooBroad
    }
}
