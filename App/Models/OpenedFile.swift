import Foundation

/// A file to open, checked on disk (`OpenedFileInspecting`): its canonical URL (standardized, symbolic links
/// resolved, as project folders are stored), its folder in the same form, and whether that folder is too broad to
/// become a project of its own (`ProjectFolderBreadth`).
struct OpenedFile: Sendable, Equatable {
    let url: URL
    let folder: URL
    let isFolderTooBroad: Bool
}
