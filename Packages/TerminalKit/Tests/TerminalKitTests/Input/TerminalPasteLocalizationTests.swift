import Foundation
@testable import TerminalKit
import Testing

/// TerminalKit's string catalog (brief T11 B test 8): every key has English and Vietnamese, the catalog holds exactly
/// the keys the code uses, and the built bundle resolves them in both languages (plural-aware line count).
struct TerminalPasteLocalizationTests {
    private static let languages = ["en", "vi"]

    /// `Sources/TerminalKit/Resources/Localizable.xcstrings`, located from this file.
    static var catalogURL: URL {
        var url = URL(filePath: #filePath)
        // Tests/TerminalKitTests/Input/<file> → the package root is four levels up.
        for _ in 0 ..< 4 {
            url = url.deletingLastPathComponent()
        }
        return url.appending(path: "Sources/TerminalKit/Resources/Localizable.xcstrings")
    }

    private static func catalogStrings() throws -> [String: Any] {
        let data = try Data(contentsOf: catalogURL)
        let root = try #require(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        return try #require(root["strings"] as? [String: Any])
    }

    /// Every value of a localization: its string unit, or each plural form's.
    private static func values(of localization: [String: Any]) -> [String] {
        if let unit = localization["stringUnit"] as? [String: Any], let value = unit["value"] as? String {
            return [value]
        }
        let plural = (localization["variations"] as? [String: Any])?["plural"] as? [String: Any] ?? [:]
        return plural.values
            .compactMap { (($0 as? [String: Any])?["stringUnit"] as? [String: Any])?["value"] as? String }
    }

    private static func bundle(_ language: String) throws -> Bundle {
        let path = try #require(TerminalPasteStrings.bundle.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test func catalogHoldsExactlyTheKeysTheCodeUses() throws {
        #expect(try Set(Self.catalogStrings().keys) == Set(TerminalPasteStrings.keys))
    }

    @Test(arguments: TerminalPasteStrings.keys)
    func everyKeyHasEnglishAndVietnamese(key: String) throws {
        let entry = try #require(try Self.catalogStrings()[key] as? [String: Any])
        let localizations = try #require(entry["localizations"] as? [String: Any])
        for language in Self.languages {
            let localization = try #require(localizations[language] as? [String: Any], "\(key) \(language)")
            let values = Self.values(of: localization)
            #expect(!values.isEmpty, "\(key) \(language)")
            #expect(values.allSatisfy { !$0.isEmpty }, "\(key) \(language)")
        }
    }

    @Test(arguments: TerminalPasteStrings.keys)
    func builtBundleResolvesBothLanguages(key: String) throws {
        for language in Self.languages {
            let text = try Self.bundle(language).localizedString(forKey: key, value: nil, table: "Localizable")
            #expect(text != key, "\(key) \(language)")
        }
    }

    @Test func lineCountMessageIsPluralAware() throws {
        let key = "terminal.paste.confirm.message"
        let english = try Self.bundle("en").localizedString(forKey: key, value: nil, table: "Localizable")
        let vietnamese = try Self.bundle("vi").localizedString(forKey: key, value: nil, table: "Localizable")
        let one = String(format: english, locale: Locale(identifier: "en"), 1)
        let three = String(format: english, locale: Locale(identifier: "en"), 3)
        #expect(one.hasPrefix("The text has 1 line "))
        #expect(three.hasPrefix("The text has 3 lines."))
        #expect(String(format: vietnamese, locale: Locale(identifier: "vi"), 3).hasPrefix("Văn bản có 3 dòng."))
    }

    @Test func messagesCarryTheirNumbers() {
        #expect(TerminalPasteStrings.confirmMessage(lineCount: 4).contains("4"))
        let tooLarge = TerminalPasteStrings.tooLargeMessage(byteCount: 600_000, limit: 524_288)
        #expect(!tooLarge.contains("%"))
        #expect(!TerminalPasteStrings.confirmTitle.isEmpty)
        #expect(!TerminalPasteStrings.tooLargeTitle.isEmpty)
    }
}
