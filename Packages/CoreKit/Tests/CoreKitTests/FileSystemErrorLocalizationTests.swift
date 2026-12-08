@testable import CoreKit
import Foundation
import Testing

struct FileSystemErrorLocalizationTests {
    static let url = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "Kite Test Folder")
    static let code = 42
    static let allCases: [FileSystemError] = [
        .notFound(url),
        .permissionDenied(url),
        .notADirectory(url),
        .readFailed(url, code: code),
        .watchFailed(url),
        .invalidName("a/b"),
        .nameTaken(url),
        .outsideProject(url),
        .projectRootNotModifiable(url),
        .writeFailed(url, code: code),
        .trashFailed(url, code: code),
        .copyFailed(url, code: code),
        .copyIntoItself(url),
        .alreadyInFolder(url),
        .replacesSource(url),
    ]

    static func bundle(for language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    static func format(_ error: FileSystemError, language: String) throws -> String {
        try bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "FileSystemErrors")
    }

    static func message(_ error: FileSystemError, language: String) throws -> String {
        let format = try format(error, language: language)
        #expect(format != error.localizationKey, "missing \(language) text for \(error.localizationKey)")
        return String(format: format, error.displayPath, code)
    }

    @Test(arguments: allCases)
    func hasEnglishAndVietnameseText(fileSystemError error: FileSystemError) throws {
        let english = try Self.message(error, language: "en")
        let vietnamese = try Self.message(error, language: "vi")
        #expect(!english.isEmpty)
        #expect(!vietnamese.isEmpty)
        #expect(english != vietnamese)
        #expect(english.contains(error.displayPath))
        #expect(vietnamese.contains(error.displayPath))
        #expect(!english.contains("fileSystem.error"))
        #expect(!vietnamese.contains("fileSystem.error"))
    }

    @Test(arguments: allCases)
    func errorDescriptionUsesCatalogKey(fileSystemError error: FileSystemError) throws {
        let description = try #require(error.errorDescription)
        let candidates = try ["en", "vi"].map { try Self.message(error, language: $0) }
        #expect(candidates.contains(description))
    }

    @Test(arguments: allCases)
    func formatDiffersFromItsKeyInBothLanguages(fileSystemError error: FileSystemError) throws {
        for language in ["en", "vi"] {
            #expect(try Self.format(error, language: language) != error.localizationKey)
        }
    }

    @Test(arguments: [
        FileSystemError.readFailed(url, code: code),
        .writeFailed(url, code: code),
        .trashFailed(url, code: code),
        .copyFailed(url, code: code),
    ])
    func codedErrorsIncludePathAndCode(fileSystemError error: FileSystemError) throws {
        for language in ["en", "vi"] {
            let message = try Self.message(error, language: language)
            #expect(message.contains(String(Self.code)))
            #expect(message.contains(Self.url.path(percentEncoded: false)))
        }
    }

    @Test func invalidNameQuotesTheNameNotAPath() throws {
        let error = FileSystemError.invalidName("a:b")
        #expect(error.displayPath == "a:b")
        #expect(try Self.message(error, language: "en").contains("“a:b”"))
    }
}
