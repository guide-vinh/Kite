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
        // 22 (brief 16) + several-files title and Save All (brief 18 round A) + tab menu, Window menu items, tab
        // and strip accessibility labels (round B) + the two move-to-Trash messages (fix round 1) − the editor
        // header's unsaved-dot label (brief 21: the header is gone; the dot is in the tab) + the path bar's label
        // (Floating Glass piece B) + the empty editor's title, sentence and two key cap hints (piece C) + 7 Edit menu
        // items and 4 Go to Line card texts (step 25 round A2) + the ⇧⇧ Search everywhere key cap hint (piece E2)
        // + View > Soft Wrap and Show Whitespace (step 44) + Edit > Select Next Occurrence (step 44 item 4)
        // + View > Fold, Unfold, Fold All, Unfold All (step 44 item 5) + Go to Line's past-the-end hint (UX2-55)
        // + the two Mark resolved messages (review C-m5) + the deleted-on-disk bar's Save and Close (AUDITBASIC 4)
        // + SPLIT's two tab menu items, four Window menu items and the divider's label.
        // + the undecodable-image notice (AUDIT3 IM2) + a repeated name's folder hint label (SMALLUX).
        #expect(english.count == 73)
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
        // AUDITBASIC: the 2 MiB limit read "2.1 MB" (decimal) while sizes elsewhere were binary; one style now.
        let readOnlyEnglish = EditorNotice.readOnlyTooLarge(limit: Limits.maxEditableFileSize).message(
            bundle: english,
            locale: enLocale
        )
        #expect(readOnlyEnglish.contains(FileSizeText.string(Limits.maxEditableFileSize, locale: enLocale)))
        #expect(readOnlyEnglish.contains("2 MB"), "\(readOnlyEnglish)")
        #expect(!readOnlyEnglish.contains("2.1"), "\(readOnlyEnglish)")
        for notice in [EditorNotice.notFound, .readOnlyNotWritable, .deletedOnDisk] {
            #expect(!notice.message(bundle: english, locale: enLocale).hasPrefix("editor."))
            #expect(notice.message(bundle: english, locale: enLocale) != notice.message(
                bundle: vietnamese,
                locale: viLocale
            ))
        }
    }

    @Test func dialogTitleNamesTheFile() throws {
        let prompt = UnsavedChangesPrompt(fileNames: ["main.swift"], reason: .closeTab)
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(prompt.title(bundle: english) == "Do you want to save the changes you made to “main.swift”?")
        #expect(prompt.title(bundle: vietnamese) == "Bạn có muốn lưu các thay đổi trong “main.swift” không?")
        #expect(prompt.saveTitle(bundle: english) == "Save")
        #expect(prompt.message(bundle: english) == "Your changes will be lost if you don't save them.")
    }

    /// VoiceOver labels of editor tabs: "<name>, preview" / "<name>, edited", the plain name otherwise.
    @Test func tabAccessibilityLabelsReadInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let enLocale = Locale(identifier: "en_US")
        let viLocale = Locale(identifier: "vi_VN")
        func label(_ isPreview: Bool, _ isDirty: Bool, _ bundle: Bundle, _ locale: Locale) -> String {
            EditorTabLabel.accessibilityLabel(
                fileName: "a.swift", isPreview: isPreview, isDirty: isDirty, bundle: bundle, locale: locale
            )
        }
        #expect(label(true, false, english, enLocale) == "a.swift, preview")
        #expect(label(false, true, english, enLocale) == "a.swift, edited")
        #expect(label(false, false, english, enLocale) == "a.swift")
        #expect(label(true, false, vietnamese, viLocale) == "a.swift, xem trước")
        #expect(label(false, true, vietnamese, viLocale) == "a.swift, đã sửa")
    }

    /// A tab whose name repeats in the window reads its folder hint, before "edited" / "preview" (SMALLUX).
    @Test func tabWithAFolderHintReadsItInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        func label(_ isDirty: Bool, _ bundle: Bundle, _ locale: Locale) -> String {
            EditorTabLabel.accessibilityLabel(
                fileName: "dropped.txt", folderHint: "a/src", isPreview: false, isDirty: isDirty, bundle: bundle,
                locale: locale
            )
        }
        #expect(label(false, english, Locale(identifier: "en_US")) == "dropped.txt, in a/src")
        #expect(label(true, english, Locale(identifier: "en_US")) == "dropped.txt, in a/src, edited")
        #expect(label(false, vietnamese, Locale(identifier: "vi_VN")) == "dropped.txt, trong a/src")
    }

    @Test func tabTooltipIsTheProjectRelativePath() {
        let root = URL(filePath: "/project", directoryHint: .isDirectory)
        #expect(EditorTabLabel.help(for: URL(filePath: "/project/src/a.swift"), projectRoot: root) == "src/a.swift")
        #expect(EditorTabLabel.help(for: URL(filePath: "/repo/b.md"), projectRoot: root) == "/repo/b.md")
    }

    /// Several dirty tabs (window close, quit, Close Others): one question counting and listing the files, Save All.
    @Test func dialogForSeveralFilesListsThemAndSavesAll() throws {
        let prompt = UnsavedChangesPrompt(fileNames: ["a.swift", "b.swift"], reason: .closeWindow)
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let enLocale = Locale(identifier: "en_US")
        let viLocale = Locale(identifier: "vi_VN")
        #expect(prompt.isMultiple)
        #expect(prompt
            .title(bundle: english, locale: enLocale) == "Do you want to save the changes you made to 2 files?")
        #expect(prompt.title(bundle: vietnamese, locale: viLocale) == "Bạn có muốn lưu các thay đổi trong 2 tệp không?")
        #expect(prompt.saveTitle(bundle: english) == "Save All")
        #expect(prompt.saveTitle(bundle: vietnamese) == "Lưu tất cả")
        #expect(prompt
            .message(bundle: english) == "a.swift\nb.swift\n\nYour changes will be lost if you don't save them.")
    }

    /// Trashing a file with unsaved changes: the text tells what Save / Don't Save do (the tab stays open), not
    /// that the changes will be lost.
    @Test func trashDialogSaysChangesStayOpen() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let one = UnsavedChangesPrompt(fileNames: ["a.swift"], reason: .moveToTrash)
        let several = UnsavedChangesPrompt(fileNames: ["a.swift", "b.swift"], reason: .moveToTrash)
        let closing = UnsavedChangesPrompt(fileNames: ["a.swift"], reason: .closeWindow)
        #expect(one.message(bundle: english) == "Save writes your changes before the file goes to the Trash. "
            + "Don't Save moves the saved version to the Trash; your changes stay open in the editor tab.")
        #expect(one.message(bundle: english) != closing.message(bundle: english))
        #expect(one.message(bundle: vietnamese).hasPrefix("Lưu sẽ ghi các thay đổi"))
        #expect(one.message(bundle: vietnamese) != closing.message(bundle: vietnamese))
        #expect(several.message(bundle: english).hasPrefix("a.swift\nb.swift\n\nSave All writes your changes"))
        #expect(several.message(bundle: vietnamese).contains("Lưu tất cả sẽ ghi"))
        #expect(one.saveTitle(bundle: english) == "Save")
        #expect(several.saveTitle(bundle: english) == "Save All")
    }
}
