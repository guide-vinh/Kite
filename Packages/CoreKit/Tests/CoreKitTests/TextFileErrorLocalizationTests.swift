@testable import CoreKit
import Foundation
import Testing

struct TextFileErrorLocalizationTests {
    static let path = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "Kite text ü.txt")
        .path(percentEncoded: false)
    static let allCases: [TextFileError] = [
        .notFound(path: path),
        .unreadable(path: path),
        .isDirectory(path: path),
        .writeFailed(path: path),
        .cannotEncode(path: path),
        .permissionDenied(path: path),
        .changedOnDisk(path: path),
    ]

    static func message(_ error: TextFileError, language: String) throws -> String {
        let format = try FileSystemErrorLocalizationTests.bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "TextFileErrors")
        #expect(format != error.localizationKey, "missing \(language) text for \(error.localizationKey)")
        return String(format: format, error.displayPath)
    }

    @Test(arguments: allCases)
    func hasEnglishAndVietnameseText(textFileError error: TextFileError) throws {
        let english = try Self.message(error, language: "en")
        let vietnamese = try Self.message(error, language: "vi")
        #expect(!english.isEmpty)
        #expect(!vietnamese.isEmpty)
        #expect(english != vietnamese)
        #expect(english.contains(error.displayPath))
        #expect(vietnamese.contains(error.displayPath))
    }

    @Test(arguments: allCases)
    func errorDescriptionUsesCatalogKey(textFileError error: TextFileError) throws {
        let description = try #require(error.errorDescription)
        let candidates = try ["en", "vi"].map { try Self.message(error, language: $0) }
        #expect(candidates.contains(description))
    }

    @Test func everyCaseHasItsOwnKey() {
        let keys = Set(Self.allCases.map(\.localizationKey))
        #expect(keys.count == Self.allCases.count)
    }

    @Test func homeFolderIsAbbreviated() throws {
        let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: "notes.txt")
        let error = TextFileError.writeFailed(path: home.path(percentEncoded: false))
        #expect(error.displayPath == "~/notes.txt")
        let description = try #require(error.errorDescription)
        #expect(description.contains("~/notes.txt"))
        #expect(error.path == home.path(percentEncoded: false))
    }
}
