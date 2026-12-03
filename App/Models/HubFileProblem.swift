import Foundation

/// Why a hub dashboard file was not read (HUBV2): shown as a one-line reason, never hidden.
enum HubFileProblem: Sendable, Equatable {
    /// The file does not exist.
    case missing
    /// Larger than `Limits.hubDashboardMaxFileBytes`: not read.
    case tooLarge
    /// It exists but could not be read, or is not UTF-8 text.
    case unreadable
    /// The project's `path` in `projects.md` is empty.
    case noPath
    /// The project's folder does not exist.
    case folderMissing
}
