import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `save` refuses to overwrite a disk copy another program changed since the editor's fingerprint was taken
/// (FR-EDIT-08: only Keep Mine lets the next save overwrite).
struct TextFileServiceConflictTests {
    private static let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))

    @Test func staleFingerprintThrowsChangedOnDiskAndWritesNothing() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("shared file ü.txt", contents: "loaded\n")
        let loaded = try #require(try await service.fingerprint(of: url))
        let theirs = Data("written by another program\n".utf8)
        try theirs.write(to: url)

        await #expect(throws: TextFileError.changedOnDisk(path: url.path(percentEncoded: false))) {
            try await service.save("mine\n", to: url, format: Self.format, expected: loaded)
        }

        #expect(try Data(contentsOf: url) == theirs)
        let names = try FileManager.default.contentsOfDirectory(atPath: directory.url.path(percentEncoded: false))
        #expect(names == ["shared file ü.txt"], "no temporary file is left behind")
    }

    @Test func currentFingerprintWrites() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("notes.txt", contents: "loaded\n")
        try Data("written by another program\n".utf8).write(to: url)
        let current = try #require(try await service.fingerprint(of: url))

        let saved = try await service.save("mine\n", to: url, format: Self.format, expected: current)

        #expect(try String(contentsOf: url, encoding: .utf8) == "mine\n")
        #expect(try await service.fingerprint(of: url) == saved)
    }

    @Test func staleFingerprintThroughSymlinkComparesTheTarget() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let target = try directory.makeFile("target.txt", contents: "loaded\n")
        let link = try directory.makeSymlink("link.txt", destination: "target.txt")
        let loaded = try #require(try await service.fingerprint(of: link))
        try Data("theirs, longer\n".utf8).write(to: target)

        await #expect(throws: TextFileError.changedOnDisk(path: link.path(percentEncoded: false))) {
            try await service.save("mine\n", to: link, format: Self.format, expected: loaded)
        }

        #expect(try String(contentsOf: target, encoding: .utf8) == "theirs, longer\n")
    }
}
