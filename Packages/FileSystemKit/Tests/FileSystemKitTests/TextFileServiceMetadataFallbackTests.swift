import CoreKit
import Darwin
import FileSystemKit
import Foundation
import Testing

/// A save on a volume without extended-attribute/ACL support (exFAT, FAT, some SMB shares) still succeeds; any other
/// metadata copy error fails it. The copy is faked so each `errno` can be chosen.
struct TextFileServiceMetadataFallbackTests {
    private static let format = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .lf)
    private static let original = "old\n"
    private static let edited = "new\n"
    private static let fileName = "plain file.txt"

    private static func service(copyError: Int32) -> FileManagerTextFileService {
        FileManagerTextFileService(
            loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"),
            copyMetadata: { _, _ in copyError }
        )
    }

    @Test(arguments: [ENOTSUP, EOPNOTSUPP])
    func unsupportedMetadataStillSaves(copyError: Int32) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile(Self.fileName, contents: Self.original)

        let service = Self.service(copyError: copyError)
        _ = try await service.saveOverCurrentCopy(Self.edited, to: url, format: Self.format)

        #expect(try String(contentsOf: url, encoding: .utf8) == Self.edited)
        #expect(try Self.entries(in: directory) == [Self.fileName])
    }

    @Test func otherMetadataErrorFailsSave() async throws {
        try await expectFailedSave(copyError: EIO, expected: TextFileError.writeFailed(path:))
    }

    @Test func permissionMetadataErrorFailsSave() async throws {
        try await expectFailedSave(copyError: EACCES, expected: TextFileError.permissionDenied(path:))
    }

    private func expectFailedSave(copyError: Int32, expected: (String) -> TextFileError) async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile(Self.fileName, contents: Self.original)

        await #expect(throws: expected(url.path(percentEncoded: false))) {
            let service = Self.service(copyError: copyError)
            _ = try await service.saveOverCurrentCopy(Self.edited, to: url, format: Self.format)
        }

        #expect(try String(contentsOf: url, encoding: .utf8) == Self.original)
        #expect(try Self.entries(in: directory) == [Self.fileName])
    }

    /// Every entry in the directory, hidden ones included, so a leftover `.…kite-save-….tmp` file shows up.
    private static func entries(in directory: TemporaryDirectory) throws -> [String] {
        try FileManager.default.contentsOfDirectory(atPath: directory.url.path(percentEncoded: false)).sorted()
    }
}
