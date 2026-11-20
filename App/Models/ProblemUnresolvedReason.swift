import Foundation

/// Why a problem's path does not open a file.
enum ProblemUnresolvedReason: Sendable, Equatable {
    /// No file at the path (tried against the run's folder and the project root for a relative path).
    case missing
    /// The path leads outside the project folder.
    case outsideProject
    /// The path names something that is not a regular file (a folder, a device).
    case notARegularFile
}
