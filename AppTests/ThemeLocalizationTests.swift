import Foundation
@testable import Kite
import Testing

/// The theme names (`Themes` table) exist in English and Vietnamese with the agreed names.
struct ThemeLocalizationTests {
    private static let english: [ThemeID: String] = [
        .kiteSky: "Kite Sky", .graphite: "Graphite", .paper: "Paper",
        .fern: "Fern", .dusk: "Dusk", .highContrast: "High Contrast",
    ]
    private static let vietnamese: [ThemeID: String] = [
        .kiteSky: "Kite Sky", .graphite: "Graphite", .paper: "Giấy",
        .fern: "Dương xỉ", .dusk: "Hoàng hôn", .highContrast: "Tương phản cao",
    ]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Themes",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyThemeHasItsNameInBothLanguages() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(english.count == ThemeID.allCases.count)
        #expect(Set(english.keys) == Set(vietnamese.keys))
        for theme in ThemeID.allCases {
            let key = "theme.name.\(theme.rawValue)"
            #expect(english[key] == Self.english[theme], "en \(key)")
            #expect(vietnamese[key] == Self.vietnamese[theme], "vi \(key)")
        }
    }

    /// `displayName` reads the table (either language, depending on the machine; never the raw key).
    @Test(arguments: ThemeID.allCases)
    func displayNameIsLocalized(theme: ThemeID) {
        let name = theme.displayName
        #expect([Self.english[theme], Self.vietnamese[theme]].contains(name))
    }
}
