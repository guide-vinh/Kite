import Foundation
@testable import Kite
import Testing

/// The `Editor` string table ships complete English and Vietnamese tables, and the formatted notices read in both.
struct EditorLocalizationTests {
    private static let tableName = "Editor"

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: Self.tableName,
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyEnglishKeyExistsInVietnameseWithText() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(english.count == 22) // 19 + Find Next, Find Previous, Use Selection for Find (brief 16).
        #expect(Set(english.keys) == Set(vietnamese.keys))
        #expect(vietnamese.values.allSatisfy { !$0.isEmpty })
    }

    @Test func englishValuesDifferFromTheirKeys() throws {
        for (key, value) in try table(for: "en") {
            #expect(!value.isEmpty, "\(key) is empty")
            #expect(value != key, "\(key) has no English text")
        }
    }

    @Test func vietnameseIsTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        let sameText = english.keys.filter { english[$0] == vietnamese[$0] }
        #expect(sameText == ["editor.window.title"], "only the format-only window title is identical")
    }

    @Test func noticesReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let enLocale = Locale(identifier: "en_US")
        let viLocale = Locale(identifier: "vi_VN")
        #expect(EditorNotice.binary
            .message(bundle: english, locale: enLocale) == "Binary file — not shown in the editor")
        #expect(EditorNotice.binary.message(bundle: vietnamese, locale: viLocale).hasPrefix("Tệp nhị phân"))
        let tooLarge = EditorNotice.tooLarge(limit: Limits.maxLoadableFileSize).message(
            bundle: english,
            locale: enLocale
        )
        #expect(tooLarge.hasPrefix("Larger than 2"), "\(tooLarge)")
        #expect(tooLarge.contains("MB"))
        let readOnly = EditorNotice.readOnlyTooLarge(limit: Limits.maxEditableFileSize).message(
            bundle: vietnamese,
            locale: viLocale
        )
        #expect(readOnly.hasPrefix("Chỉ đọc — lớn hơn 2"), "\(readOnly)")
        for notice in [EditorNotice.notFound, .readOnlyNotWritable, .deletedOnDisk] {
            #expect(!notice.message(bundle: english, locale: enLocale).hasPrefix("editor."))
            #expect(notice.message(bundle: english, locale: enLocale) != notice.message(
                bundle: vietnamese,
                locale: viLocale
            ))
        }
    }

    @Test func dialogTitleNamesTheFile() throws {
        let prompt = UnsavedChangesPrompt(fileName: "main.swift", reason: .switchFile)
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(prompt.title(bundle: english) == "Do you want to save the changes you made to “main.swift”?")
        #expect(prompt.title(bundle: vietnamese) == "Bạn có muốn lưu các thay đổi trong “main.swift” không?")
    }
}
