@testable import CoreKit
import Foundation
import Testing

struct ProjectTaskErrorLocalizationTests {
    static let path = "tools/thư mục/package.json"
    static let allCases: [ProjectTaskError] = [
        .unreadable(path: path), .tooLarge(path: path), .invalidPackageJSON(path: path),
    ]

    static func message(_ error: ProjectTaskError, language: String) throws -> String {
        let format = try FileSystemErrorLocalizationTests.bundle(for: language)
            .localizedString(forKey: error.localizationKey, value: nil, table: "ProjectTaskErrors")
        #expect(format != error.localizationKey, "missing \(language) text for \(error.localizationKey)")
        return String(format: format, error.path)
    }

    @Test(arguments: allCases)
    func hasEnglishAndVietnameseTextNamingThePath(projectTaskError error: ProjectTaskError) throws {
        let english = try Self.message(error, language: "en")
        let vietnamese = try Self.message(error, language: "vi")
        #expect(english.contains("“\(Self.path)”"))
        #expect(vietnamese.contains("“\(Self.path)”"))
        #expect(english != vietnamese)
    }

    @Test func englishTexts() throws {
        #expect(try Self.message(.unreadable(path: "Makefile"), language: "en")
            == "“Makefile” could not be read for tasks.")
        #expect(try Self.message(.tooLarge(path: "Makefile"), language: "en")
            == "“Makefile” is too large to read for tasks.")
        #expect(try Self.message(.invalidPackageJSON(path: "package.json"), language: "en")
            == "“package.json” is not valid JSON with a scripts object.")
    }

    @Test(arguments: allCases)
    func errorDescriptionUsesCatalogKey(projectTaskError error: ProjectTaskError) throws {
        let description = try #require(error.errorDescription)
        let candidates = try ["en", "vi"].map { try Self.message(error, language: $0) }
        #expect(candidates.contains(description))
    }
}
