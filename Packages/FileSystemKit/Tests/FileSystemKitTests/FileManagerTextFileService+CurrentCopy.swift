import CoreKit
import FileSystemKit
import Foundation
import Testing

extension FileManagerTextFileService {
    /// Saves over the file's current disk copy: its fingerprint is read just before and passed as `expected`, as the
    /// editor does for a file nobody else changed since it was loaded.
    func saveOverCurrentCopy(_ text: String, to url: URL, format: TextFileFormat) async throws -> FileFingerprint {
        let current = try #require(try await fingerprint(of: url))
        return try await save(text, to: url, format: format, expected: current)
    }
}
