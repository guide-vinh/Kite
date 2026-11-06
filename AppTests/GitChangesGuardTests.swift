import Foundation
import Testing

/// Requirement 1 of brief 29B round 2: untracked files go to the Trash, never away for good. The App's sources must not
/// name the permanent delete, nor run `git clean`.
struct GitChangesGuardTests {
    /// `App/` next to this test's own folder.
    private static var appSources: URL {
        URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appending(path: "App", directoryHint: .isDirectory)
    }

    private func swiftSources() throws -> [URL] {
        let files = FileManager.default.enumerator(at: Self.appSources, includingPropertiesForKeys: nil)
        let urls = try #require(files?.allObjects as? [URL])
        return urls.filter { $0.pathExtension == "swift" }
    }

    @Test func theAppNeverDeletesUntrackedFilesForGood() throws {
        let sources = try swiftSources()
        #expect(sources.count > 100, "the guard must really read the sources")
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("deleteUntrackedFilesDestructively"), "\(file.lastPathComponent)")
            #expect(!text.contains("\"clean\""), "\(file.lastPathComponent)")
        }
    }
}
