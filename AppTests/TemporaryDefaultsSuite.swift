import Foundation
import Testing

/// A `UserDefaults` suite for one test, stored in its own temporary directory, plus the cleanup
/// that leaves nothing on disk.
///
/// The suite name is the absolute path of a plist inside a unique temporary directory, so the
/// domain never lives in the user's Preferences folder. `remove()` empties the domain and deletes
/// the whole directory; a late write by `cfprefsd` can therefore only land in that temp directory.
final class TemporaryDefaultsSuite {
    /// Prefix of every temporary directory this type creates.
    static let directoryPrefix = "kite-tests-"
    /// File name (without extension) of the suite's plist inside its directory.
    private static let fileBaseName = "defaults"
    /// Extension of the suite's plist file.
    private static let plistExtension = "plist"

    /// The unique temporary directory that holds the suite's plist.
    let directory: URL
    /// Absolute path of the suite's plist; used as the `UserDefaults` suite name.
    let name: String
    let defaults: UserDefaults

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: Self.directoryPrefix + UUID().uuidString, directoryHint: .isDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        name = directory
            .appending(path: Self.fileBaseName, directoryHint: .notDirectory)
            .appendingPathExtension(Self.plistExtension)
            .path(percentEncoded: false)
        defaults = try #require(UserDefaults(suiteName: name))
    }

    /// Empties the domain and deletes its temporary directory. Unexpected failures are recorded as test issues.
    func remove() {
        defaults.removePersistentDomain(forName: name)
        do {
            try FileManager.default.removeItem(at: directory)
        } catch CocoaError.fileNoSuchFile {
            // The directory is already gone, so nothing is left on disk; that is the goal state.
        } catch {
            Issue.record("Could not delete defaults suite directory \(directory.path): \(error.localizedDescription)")
        }
    }
}
