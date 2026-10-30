@testable import CoreKit
import Foundation
import Testing

struct FileInfoErrorLocalizationTests {
    static let path = URL(fileURLWithPath: NSTemporaryDirectory()).appending(path: "Kite missing ü.txt")
        .path(percentEncoded: false)
    static let allCases: [FileInfoError] = [.unreadable(path: path)]

    static func message(_ error: FileInfoError, language: String) throws -> String {
        let format = try FileSystemErrorLocalizationTests.bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "FileSystemErrors")
        #expect(format != error.localizationKey, "missing \(language) text for \(error.localizationKey)")
        return String(format: format, error.displayPath)
    }

    @Test(arguments: allCases)
    func hasEnglishAndVietnameseText(fileInfoError error: FileInfoError) throws {
        let english = try Self.message(error, language: "en")
        let vietnamese = try Self.message(error, language: "vi")
        #expect(english == "The details of “\(error.displayPath)” could not be read.")
        #expect(vietnamese == "Không thể đọc thông tin của “\(error.displayPath)”.")
    }

    @Test(arguments: allCases)
    func errorDescriptionUsesCatalogKey(fileInfoError error: FileInfoError) throws {
        let description = try #require(error.errorDescription)
        let candidates = try ["en", "vi"].map { try Self.message(error, language: $0) }
        #expect(candidates.contains(description))
    }

    @Test func homeFolderIsAbbreviated() {
        let home = FileManager.default.homeDirectoryForCurrentUser.appending(path: "notes.txt")
        let error = FileInfoError.unreadable(path: home.path(percentEncoded: false))
        #expect(error.displayPath == "~/notes.txt")
    }
}
