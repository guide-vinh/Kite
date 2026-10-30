import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `FileManagerTextFileService.fingerprint(of:)` against a real temporary directory.
struct TextFileServiceFingerprintTests {
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    @Test func unchangedFileKeepsItsFingerprint() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("same.txt", contents: "same")
        let first = try await service.fingerprint(of: url)
        let second = try await service.fingerprint(of: url)
        #expect(first != nil)
        #expect(first == second)
    }

    @Test func externalWriteChangesFingerprint() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("with space ü.txt", contents: "before")
        let before = try #require(try await service.fingerprint(of: url))
        try Data("after, longer".utf8).write(to: url)
        let after = try #require(try await service.fingerprint(of: url))
        #expect(before != after)
        #expect(after.size == 13)
    }

    @Test func sameSizeInPlaceWriteChangesModificationDate() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("same-size.txt", contents: "aaaa")
        let path = url.path(percentEncoded: false)
        try FileManager.default.setAttributes(
            [.modificationDate: Date(timeIntervalSince1970: 1000)],
            ofItemAtPath: path
        )
        let before = try #require(try await service.fingerprint(of: url))
        let handle = try FileHandle(forWritingTo: url)
        try handle.write(contentsOf: Data("bbbb".utf8))
        try handle.close()
        let after = try #require(try await service.fingerprint(of: url))
        #expect(before.size == after.size)
        #expect(before.fileIdentifier == after.fileIdentifier)
        #expect(before.modificationDate != after.modificationDate)
    }

    @Test func deletedFileHasNoFingerprint() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("doomed.txt", contents: "x")
        try FileManager.default.removeItem(at: url)
        #expect(try await service.fingerprint(of: url) == nil)
    }

    @Test func saveReplacesTheFileIdentity() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("atomic.txt", contents: "v1")
        let before = try #require(try await service.fingerprint(of: url))
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        let saved = try await service.saveOverCurrentCopy("v2", to: url, format: format)
        #expect(saved != before)
        #expect(saved.fileIdentifier != nil)
    }
}
