import CoreKit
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
            english.count == 107, // AUDIT3 ST17: 18 more Settings controls' keywords; FOLDERLINK 1.
            """
            32 + Recent Files' menu item, placeholder, empty text and label (step 25 A2) + Search Everywhere's 21 (C) \
            + the Find in Files popup's title, summary, preview label, preview line and 6 preview notices (C2a) \
            + Search Everywhere's "Find in Files: …" row - the sidebar Search segment's title (C2b) \
            + the popup footer's 4 key cap hints (step 27 piece E3) + the Text size control's keywords (step 28) \
            - the footer's esc hint (step 31 fix round 1: esc is the field row's cap) \
            + the "Open projects in" control's keywords (step 42c) \
            + the keywords of the five Settings > Editor controls (step 44) \
            + the "Restore terminal tabs" control's keywords (step 43 B4) \
            + the "Secure input at password prompts" control's keywords (KX-SKE) \
            + Search Everywhere's "Unavailable" row hint (UX2-31) \
            + the keywords of the two Cursor and three Shell Behavior controls (step 50 Settings split) \
            + the "⌘V pastes images into AI agents" control's keywords (step 50 A8) \
            + the "Open image paths with a single click" control's keywords (IMAGECLICK)
            """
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

    /// The Find in Files popup's summary, preview header and preview notices (step 25 C2a).
    @Test func findPopupTextsReadInBothLanguages() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(SearchText.popupSummary(matches: 1200, files: 3, bundle: en, locale: Self.english)
            == "Matches: 1,200 · Files: 3")
        #expect(SearchText.popupSummary(matches: 1200, files: 3, bundle: vi, locale: Self.vietnamese)
            == "Kết quả: 1.200 · Tệp: 3")
        #expect(SearchText.previewLine(1234, bundle: en, locale: Self.english) == "Line 1234")
        #expect(SearchText.previewLine(1234, bundle: vi, locale: Self.vietnamese) == "Dòng 1234")
        let error = TextFileError.permissionDenied(path: "/p/a.swift")
        let denied = FindPreviewNotice.failed(error)
        #expect(denied.text(bundle: en, locale: Self.english)
            == "Couldn't read the file. " + error.message(locale: Self.english))
        #expect(denied.text(bundle: vi, locale: Self.vietnamese)
            == "Không đọc được tệp. " + error.message(locale: Self.vietnamese))
        #expect(error.message(locale: Self.vietnamese) != error.message(locale: Self.english))
        let notices: [FindPreviewNotice] = [.noSelection, .unavailable, .binary, .tooLarge, .lineGone]
        let english = notices.map { $0.text(bundle: en, locale: Self.english) }
        let vietnamese = notices.map { $0.text(bundle: vi, locale: Self.vietnamese) }
        #expect(english == [
            "Select a result to preview it", "No preview for this file", "No preview: the file is not text",
            "No preview: the file is too large",
            "The file changed since the search. Search again to update the results.",
        ])
        #expect(Set(vietnamese).count == notices.count)
        #expect(zip(english, vietnamese).allSatisfy { $0 != $1 })
    }

    /// Search Everywhere's hand-off row to the Find in Files popup (step 25 round C2b).
    @Test func findInFilesRowReadsInBothLanguages() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(SearchText.findInFilesRow(query: "viewModel", bundle: en, locale: Self.english)
            == "Find in Files: viewModel")
        #expect(SearchText.findInFilesRow(query: "viewModel", bundle: vi, locale: Self.vietnamese)
            == "Tìm trong các tệp: viewModel")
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
