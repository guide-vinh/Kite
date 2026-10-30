import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `FileManagerTextFileService.save` against a real temporary directory.
struct TextFileServiceSaveTests {
    static let limits = TextFileLimits(maxEditableSize: 1_000_000, maxLoadableSize: 1_000_000)
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    static func utf16(_ text: String, bigEndian: Bool) -> [UInt8] {
        text.utf16.flatMap { unit -> [UInt8] in
            let high = UInt8(unit >> 8)
            let low = UInt8(unit & 0xFF)
            return bigEndian ? [high, low] : [low, high]
        }
    }

    /// Raw file bytes in every supported encoding, BOM and line-ending kind.
    static let roundTripCases: [[UInt8]] = [
        Array("plain\nlf\n".utf8),
        Array("windows\r\nfile\r\n".utf8),
        Array("classic\rmac\r".utf8),
        Array("mixed\r\nkept\nas is\r".utf8),
        [0xEF, 0xBB, 0xBF] + Array("bom ü\n".utf8),
        [0xFF, 0xFE] + utf16("le 🪁\r\nline\r\n", bigEndian: false),
        [0xFE, 0xFF] + utf16("be chào\n", bigEndian: true),
        [],
    ]

    private func loadSnapshot(_ url: URL) async throws -> TextDocumentSnapshot {
        guard case let .text(snapshot) = try await service.load(url, limits: Self.limits) else {
            Issue.record("expected text")
            throw CancellationError()
        }
        return snapshot
    }

    private func permissions(of url: URL) throws -> Int {
        let attributes = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))
        return try #require(attributes[.posixPermissions] as? Int)
    }

    @Test(arguments: roundTripCases)
    func untouchedTextRoundTripsByteForByte(bytes: [UInt8]) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "round trip.txt")
        try Data(bytes).write(to: url)
        let snapshot = try await loadSnapshot(url)
        _ = try await service.saveOverCurrentCopy(snapshot.text, to: url, format: snapshot.format)
        #expect(try [UInt8](Data(contentsOf: url)) == bytes)
    }

    @Test func editedTextUsesTheFileLineEndingAndEncoding() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "edit.txt")
        try Data([0xFF, 0xFE] + Self.utf16("a\r\n", bigEndian: false)).write(to: url)
        let snapshot = try await loadSnapshot(url)
        _ = try await service.saveOverCurrentCopy(snapshot.text + "b\n", to: url, format: snapshot.format)
        let expected: [UInt8] = [0xFF, 0xFE] + Self.utf16("a\r\nb\r\n", bigEndian: false)
        #expect(try [UInt8](Data(contentsOf: url)) == expected)
    }

    @Test(arguments: [0o600, 0o755])
    func keepsPermissions(mode: Int) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("script.sh", contents: "echo hi\n")
        try FileManager.default.setAttributes([.posixPermissions: mode], ofItemAtPath: url.path(percentEncoded: false))
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        _ = try await service.saveOverCurrentCopy("echo bye\n", to: url, format: format)
        #expect(try permissions(of: url) == mode)
        #expect(try String(contentsOf: url, encoding: .utf8) == "echo bye\n")
    }

    @Test func saveThroughSymlinkWritesTargetAndKeepsLink() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let target = try directory.makeFile("real target.txt", contents: "old\n")
        let link = try directory.makeSymlink("link.txt", destination: "real target.txt")
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        _ = try await service.saveOverCurrentCopy("new\n", to: link, format: format)
        #expect(try String(contentsOf: target, encoding: .utf8) == "new\n")
        let destination = try FileManager.default.destinationOfSymbolicLink(atPath: link.path(percentEncoded: false))
        #expect(destination == "real target.txt")
    }

    @Test func saveOnMissingFileThrowsNotFound() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "gone.txt")
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        let anyFingerprint = FileFingerprint(modificationDate: nil, size: 0, fileIdentifier: nil)
        await #expect(throws: TextFileError.notFound(path: url.path(percentEncoded: false))) {
            try await service.save("x", to: url, format: format, expected: anyFingerprint)
        }
        #expect(!FileManager.default.fileExists(atPath: url.path(percentEncoded: false)))
    }

    @Test func noTemporaryFileIsLeftBehind() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("Ünïcödé file 🪁.md", contents: "# Title\n")
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        let fingerprint = try await service.saveOverCurrentCopy("# New\n", to: url, format: format)
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.url.path(percentEncoded: false))
        #expect(names == ["Ünïcödé file 🪁.md"])
        #expect(try await service.fingerprint(of: url) == fingerprint)
    }

    @Test func failedSaveInReadOnlyFolderLeavesNoTemporaryFile() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let folder = try directory.makeDirectory("locked")
        let url = folder.appending(path: "file.txt")
        try Data("old".utf8).write(to: url)
        let folderPath = folder.path(percentEncoded: false)
        chmod(folderPath, 0o555)
        defer { chmod(folderPath, 0o755) }
        let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
        await #expect(throws: TextFileError.permissionDenied(path: url.path(percentEncoded: false))) {
            try await service.saveOverCurrentCopy("new", to: url, format: format)
        }
        #expect(try FileManager.default.contentsOfDirectory(atPath: folderPath) == ["file.txt"])
        #expect(try String(contentsOf: url, encoding: .utf8) == "old")
    }
}
