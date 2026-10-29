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
    ]

    static func bundle(for language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    static func message(_ error: FileSystemError, language: String) throws -> String {
        let format = try bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "FileSystemErrors")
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
        #expect(english.contains(Self.url.path(percentEncoded: false)))
        #expect(vietnamese.contains(Self.url.path(percentEncoded: false)))
        #expect(!english.contains("fileSystem.error"))
        #expect(!vietnamese.contains("fileSystem.error"))
    }

    @Test(arguments: allCases)
    func errorDescriptionUsesCatalogKey(fileSystemError error: FileSystemError) throws {
        let description = try #require(error.errorDescription)
        let candidates = try ["en", "vi"].map { try Self.message(error, language: $0) }
        #expect(candidates.contains(description))
    }

    @Test func readFailedIncludesCode() throws {
        let english = try Self.message(.readFailed(Self.url, code: Self.code), language: "en")
        #expect(english.contains(String(Self.code)))
    }
}
