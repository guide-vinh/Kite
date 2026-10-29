import Foundation
@testable import Kite
import Testing

struct LocalizationTests {
    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Localizable",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test(arguments: [
        ProjectOpenError.notFound(path: "/tmp/missing"),
        ProjectOpenError.notADirectory(path: "/tmp/file.txt"),
    ])
    func projectOpenErrorDescriptionIsLocalized(openError: ProjectOpenError) throws {
        let description = try #require(openError.errorDescription)
        #expect(!description.isEmpty)
        #expect(!description.hasPrefix("error.project."))
        #expect(description.contains("/tmp/"))
    }

    @Test func englishErrorStringsDifferFromTheirKeys() throws {
        let english = try table(for: "en")
        for key in ["error.project.notFound", "error.project.notADirectory"] {
            let value = try #require(english[key])
            #expect(!value.isEmpty)
            #expect(value != key)
        }
    }

    @Test func vietnameseTableHasEveryEnglishKey() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(!english.isEmpty)
        #expect(Set(english.keys).subtracting(vietnamese.keys).isEmpty)
    }

    @Test func launchPlaceholderIsGone() throws {
        #expect(try table(for: "en")["app.launch.placeholder"] == nil)
        #expect(try table(for: "vi")["app.launch.placeholder"] == nil)
    }
}
