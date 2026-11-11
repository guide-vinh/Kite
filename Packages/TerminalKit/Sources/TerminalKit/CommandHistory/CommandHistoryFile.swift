import CoreKit
import CryptoKit
import Foundation

/// The saved form of one project's history (FR-TERM-20): a format version, the project's canonical path (checked on
/// read, so a file never serves another project) and the entries, newest first.
struct CommandHistoryFile: Codable, Equatable {
    /// The format this build writes. A file with a higher version is from a newer Kite: not read, never overwritten.
    static let currentVersion = 1
    static let fileExtension = "json"

    let version: Int
    let project: String
    let entries: [CommandHistoryEntry]

    init(project: String, entries: [CommandHistoryEntry]) {
        version = Self.currentVersion
        self.project = project
        self.entries = entries
    }

    /// The canonical path the history is kept under: the standardized file path, without a trailing slash.
    static func canonicalPath(of project: URL) -> String {
        let path = project.standardizedFileURL.path(percentEncoded: false)
        guard path.count > 1, path.hasSuffix("/") else {
            return path
        }
        return String(path.dropLast())
    }

    /// The file name of `path`'s history: the SHA-256 of the path's UTF-8 bytes in lowercase hex, then `.json`.
    static func fileName(forCanonicalPath path: String) -> String {
        let digest = SHA256.hash(data: Data(path.utf8))
        return digest.map { String(format: "%02x", $0) }.joined() + "." + fileExtension
    }
}
