import CoreKit
import FileSystemKit
import Foundation
import Testing

/// Runs against a real temporary directory, removed after each test.
struct FileManagerFileInfoProviderTests {
    private let provider = FileManagerFileInfoProvider()

    @Test func readsSizeAndModificationDateOfAFile() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let file = directory.url.appending(path: "notes ü.txt")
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
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let info = try await provider.info(for: directory.url)
        #expect(info.isDirectory)
    }

    @Test func missingFileIsUnreadable() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let missing = directory.url.appending(path: "missing.txt")
        await #expect(throws: FileInfoError.unreadable(path: missing.path(percentEncoded: false))) {
            try await provider.info(for: missing)
        }
    }
}
