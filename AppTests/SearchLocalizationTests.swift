import Foundation
@testable import Kite
import Testing

/// The `Search` string table ships complete English and Vietnamese tables, and its formatted texts read in both with
/// locale-formatted counts.
struct SearchLocalizationTests {
    private static let tableName = "Search"
    private static let english = Locale(identifier: "en_US")
    private static let vietnamese = Locale(identifier: "vi_VN")

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: Self.tableName, ofType: "strings", inDirectory: nil, forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyEnglishKeyExistsInVietnameseWithText() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(
            english.count == 57,
            "32 + Recent Files' menu item, placeholder, empty text and label (step 25 A2) + Search Everywhere's 21 (C)"
        )
        #expect(Set(english.keys) == Set(vietnamese.keys))
        #expect(vietnamese.values.allSatisfy { !$0.isEmpty })
        for (key, value) in english {
            #expect(value != key, "\(key) has no English text")
        }
    }

    @Test func vietnameseIsTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        let sameText = english.keys.filter { english[$0] == vietnamese[$0] }
        #expect(sameText.isEmpty, "untranslated: \(sameText)")
    }

    /// The regex toggle's tooltip says that a case-insensitive regex is ASCII-only inside a repository (FR-SEARCH-05).
    @Test func regexHelpSaysCaseInsensitiveRegexIsASCIIOnlyInARepository() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(SearchText.regexOptionHelp(bundle: en, locale: Self.english) == """
        Use Regular Expression. Inside a git repository, a regular expression ignores case for ASCII letters only \
        (Match Case off).
        """)
        #expect(SearchText.regexOptionHelp(bundle: vi, locale: Self.vietnamese) == """
        Dùng biểu thức chính quy. Trong kho git, biểu thức chính quy chỉ bỏ qua chữ hoa/thường với chữ cái ASCII \
        (khi tắt Phân biệt chữ hoa/thường).
        """)
    }

    @Test func noticesFormatCountsForTheLocale() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(SearchText.truncatedNotice(limit: 2000, bundle: en, locale: Self.english)
            == "Showing first 2,000 results")
        #expect(SearchText.truncatedNotice(limit: 2000, bundle: vi, locale: Self.vietnamese)
            == "Đang hiển thị 2.000 kết quả đầu tiên")
        #expect(SearchText.cappedFileNotice(count: 100, bundle: en, locale: Self.english)
            == "First 100 matches in this file")
        #expect(SearchText.cappedFileNotice(count: 100, bundle: vi, locale: Self.vietnamese)
            == "100 kết quả đầu tiên trong tệp này")
    }

    @Test func accessibilityLabelsReadInBothLanguages() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(SearchText.lineLabel(line: 1234, text: "let x", bundle: en, locale: Self.english)
            == "Line 1234: let x")
        #expect(SearchText.lineLabel(line: 7, text: "let x", bundle: vi, locale: Self.vietnamese) == "Dòng 7: let x")
        #expect(SearchText.fileLabel(path: "src/a.swift", count: 1200, bundle: en, locale: Self.english)
            == "src/a.swift, matches: 1,200")
        let root = URL(filePath: "/p", directoryHint: .isDirectory)
        let file = QuickOpenRow(file: URL(filePath: "/p/src/a.swift"), root: root)
        let atRoot = QuickOpenRow(file: URL(filePath: "/p/README.md"), root: root)
        #expect(SearchText.quickOpenRowLabel(file, bundle: en, locale: Self.english) == "a.swift, in src")
        #expect(SearchText.quickOpenRowLabel(file, bundle: vi, locale: Self.vietnamese) == "a.swift, trong src")
        #expect(SearchText.quickOpenRowLabel(atRoot, bundle: en, locale: Self.english) == "README.md")
    }
}
