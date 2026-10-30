import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `FileManagerTextFileService.load` against a real temporary directory.
struct TextFileServiceLoadTests {
    static let limits = TextFileLimits(maxEditableSize: 100, maxLoadableSize: 1000)
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    private func write(_ bytes: [UInt8], named name: String, in directory: TemporaryDirectory) throws -> URL {
        let url = directory.url.appending(path: name)
        try Data(bytes).write(to: url)
        return url
    }

    private func snapshot(_ result: TextFileLoadResult) throws -> TextDocumentSnapshot {
        guard case let .text(snapshot) = result else {
            Issue.record("expected text, got \(result)")
            throw CancellationError()
        }
        return snapshot
    }

    @Test func loadsTextWithFormatAndFingerprint() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write(Array("a\r\nb\r\n".utf8), named: "notes ü 🪁.txt", in: directory)
        let snapshot = try await snapshot(service.load(url, limits: Self.limits))
        #expect(snapshot.text == "a\nb\n")
        #expect(snapshot.format == TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .crlf))
        #expect(snapshot.url == url)
        #expect(!snapshot.isReadOnly)
        #expect(snapshot.readOnlyReason == nil)
        #expect(snapshot.fingerprint.size == 6)
        #expect(try await snapshot.fingerprint == service.fingerprint(of: url))
    }

    @Test func binaryFileIsReportedWithItsSize() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write([0x89, 0x50, 0x4E, 0x47, 0x00, 0x01], named: "image.png", in: directory)
        #expect(try await service.load(url, limits: Self.limits) == .binary(size: 6))
    }

    @Test func fileOverLoadableLimitIsNotRead() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write([UInt8](repeating: 0x61, count: 1001), named: "big.log", in: directory)
        // Unreadable content proves the size check happens before reading.
        chmod(url.path(percentEncoded: false), 0o000)
        defer { chmod(url.path(percentEncoded: false), 0o600) }
        #expect(try await service.load(url, limits: Self.limits) == .tooLarge(size: 1001))
    }

    @Test func fileOverEditableLimitIsReadOnly() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write([UInt8](repeating: 0x61, count: 101), named: "medium.txt", in: directory)
        let snapshot = try await snapshot(service.load(url, limits: Self.limits))
        #expect(snapshot.isReadOnly)
        #expect(snapshot.readOnlyReason == .tooLargeToEdit)
        #expect(snapshot.text.count == 101)
    }

    @Test func fileWithoutWritePermissionIsReadOnly() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write(Array("locked".utf8), named: "locked.txt", in: directory)
        chmod(url.path(percentEncoded: false), 0o444)
        let snapshot = try await snapshot(service.load(url, limits: Self.limits))
        #expect(snapshot.isReadOnly)
        #expect(snapshot.readOnlyReason == .notWritable)
    }

    @Test func missingFileThrowsNotFound() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "missing file.txt")
        await #expect(throws: TextFileError.notFound(path: url.path(percentEncoded: false))) {
            try await service.load(url, limits: Self.limits)
        }
    }

    @Test func folderThrowsIsDirectory() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let folder = try directory.makeDirectory("Sources")
        await #expect(throws: TextFileError.isDirectory(path: folder.path(percentEncoded: false))) {
            try await service.load(folder, limits: Self.limits)
        }
    }

    @Test func unreadableFileThrowsPermissionDenied() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try write(Array("secret".utf8), named: "no-read.txt", in: directory)
        chmod(url.path(percentEncoded: false), 0o000)
        defer { chmod(url.path(percentEncoded: false), 0o600) }
        await #expect(throws: TextFileError.permissionDenied(path: url.path(percentEncoded: false))) {
            try await service.load(url, limits: Self.limits)
        }
    }
}
