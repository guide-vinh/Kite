import Foundation
@testable import Kite
import Testing

/// The `SettingsErrors` string table (F9) ships complete English and Vietnamese messages.
struct SettingsErrorsLocalizationTests {
    private static let keys = ["settings.error.unreadable", "settings.error.notSaved"]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: SettingsError.table,
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyMessageExistsInEnglishAndVietnameseAndDiffers() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(Set(english.keys) == Set(Self.keys))
        #expect(Set(vietnamese.keys) == Set(Self.keys))
        for key in Self.keys {
            let englishValue = try #require(english[key])
            let vietnameseValue = try #require(vietnamese[key])
            #expect(englishValue != key)
            #expect(!vietnameseValue.isEmpty)
            #expect(englishValue != vietnameseValue, "\(key) is not translated")
            #expect(englishValue.contains("%@") && vietnameseValue.contains("%@"), "\(key) drops the key name")
        }
    }

    @Test(arguments: [SettingsError.unreadable(key: "layout.sidebarWidth"), .notSaved(key: "layout.sidebarWidth")])
    func descriptionIsASentenceNamingTheKey(error: SettingsError) throws {
        let description = try #require(error.errorDescription)
        #expect(description.contains("layout.sidebarWidth"))
        #expect(!description.hasPrefix("settings.error."))
        #expect(description.count > "layout.sidebarWidth".count + 20)
    }
}
