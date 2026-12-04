import CoreKit
import FileSystemKit
import Foundation
import Testing

/// `FileManagerTextFileService.create` (Save of an open file deleted on disk) against a real temporary directory.
struct TextFileServiceCreateTests {
    private let service = FileManagerTextFileService(loggerFactory: LoggerFactory(subsystem: "FileSystemKitTests"))
    private let crlf = TextFileFormat(encoding: .utf8, hasByteOrderMark: false, lineEnding: .crlf)

    @Test func writesANewFileInTheDocumentFormat() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "gone again ü.txt")
        let fingerprint = try await service.create("a\nb\n", at: url, format: crlf)
        #expect(try Data(contentsOf: url) == Data("a\r\nb\r\n".utf8))
        #expect(try await service.fingerprint(of: url) == fingerprint)
    }

    @Test func neverReplacesAFileThatIsBack() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = try directory.makeFile("back.txt", contents: "theirs\n")
        await #expect(throws: TextFileError.changedOnDisk(path: url.path(percentEncoded: false))) {
            try await service.create("mine\n", at: url, format: crlf)
        }
        #expect(try String(contentsOf: url, encoding: .utf8) == "theirs\n")
    }

    @Test func aMissingFolderThrowsNotFound() async throws {
        let directory = try TemporaryDirectory()
        defer { directory.remove() }
        let url = directory.url.appending(path: "gone/file.txt")
        await #expect(throws: TextFileError.notFound(path: url.path(percentEncoded: false))) {
            try await service.create("x", at: url, format: crlf)
        }
    }
}
