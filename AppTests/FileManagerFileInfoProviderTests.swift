import Foundation
@testable import Kite
import Testing

/// Runs against a real temporary directory, removed afterwards.
final class FileManagerFileInfoProviderTests {
    private let root: URL
    private let provider = FileManagerFileInfoProvider()

    init() throws {
        root = FileManager.default.temporaryDirectory.appending(
            path: "kite-fileinfo-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
    }

    deinit {
        do {
            try FileManager.default.removeItem(at: root)
        } catch {
            Issue.record("Could not remove temp dir: \(error)")
        }
    }

    @Test func readsSizeAndModificationDateOfAFile() async throws {
        let file = root.appending(path: "notes ü.txt")
        let bytes = Data(repeating: 0x61, count: 1234)
        try bytes.write(to: file)
        let date = Date(timeIntervalSince1970: 1_600_000_000)
        try FileManager.default.setAttributes([.modificationDate: date], ofItemAtPath: file.path(percentEncoded: false))
        let info = try await provider.info(for: file)
        #expect(info.size == 1234)
        #expect(info.modificationDate == date)
        #expect(!info.isDirectory)
        #expect(info.url == file)
    }

    @Test func folderIsReportedAsDirectory() async throws {
        let info = try await provider.info(for: root)
        #expect(info.isDirectory)
    }

    @Test func missingFileIsUnreadable() async {
        let missing = root.appending(path: "missing.txt")
        await #expect(throws: FileInfoError.unreadable(path: missing.path(percentEncoded: false))) {
            try await self.provider.info(for: missing)
        }
    }
}
