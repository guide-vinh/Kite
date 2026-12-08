import CoreKit
import Foundation
@testable import Kite
import Testing

/// The banner's words after a drop (`FileImportReport`), English and Vietnamese.
struct FileImportReportTests {
    private let english = Locale(identifier: "en")
    private let vietnamese = Locale(identifier: "vi")

    @Test func aCompleteVisibleDropAndAnEarlyCancelSayNothing() {
        #expect(FileImportReport(total: 2, copied: 2, failure: nil) == nil)
        #expect(FileImportReport(total: 2, copied: 0, failure: nil) == nil)
    }

    @Test func aPartialDropSaysHowManyAndWhy() throws {
        let url = URL(filePath: "/elsewhere/a.txt")
        let report = try #require(FileImportReport(total: 3, copied: 2, failure: .permissionDenied(url)))
        #expect(report.message(locale: english).hasPrefix("Copied 2 of 3 items. "))
        #expect(report.message(locale: english).contains("/elsewhere/a.txt"))
        #expect(report.message(locale: vietnamese).hasPrefix("Đã sao chép 2 trong số 3 mục. "))
    }

    @Test func oneFailedItemIsOnlyItsError() throws {
        let error = FileSystemError.copyIntoItself(URL(filePath: "/elsewhere/a"))
        let report = try #require(FileImportReport(total: 1, copied: 0, failure: error))
        #expect(report.message(locale: english) == error.message(locale: english))
    }

    @Test(arguments: [
        ([TreeHidingRule.gitignore] as Set, "turn off “Respect .gitignore”", "tắt “Tuân theo .gitignore”"),
        ([.hiddenFiles] as Set, "turn on “Show Hidden Files” in", "bật “Hiện tệp ẩn” trong"),
        ([.hiddenFiles, .gitignore] as Set, "“Show Hidden Files” and turn off", "“Hiện tệp ẩn” và tắt"),
    ] as [(Set<TreeHidingRule>, String, String)])
    func aHiddenCopyNamesTheOption(rules: Set<TreeHidingRule>, english en: String, vietnamese vi: String) throws {
        let report = try #require(FileImportReport(
            total: 1, copied: 1, failure: nil, hiddenNames: ["data.csv"], hidingRules: rules
        ))
        #expect(report.message(locale: english).hasPrefix("“data.csv” was copied but is hidden in the tree. "))
        #expect(report.message(locale: english).contains(en))
        #expect(report.message(locale: vietnamese).contains(vi))
    }
}
