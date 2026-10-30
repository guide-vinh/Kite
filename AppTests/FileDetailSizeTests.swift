import CoreKit
import Foundation
@testable import Kite
import Testing

/// The Get Info size uses the file byte-count style (decimal units, as Finder) in the given locale.
struct FileDetailSizeTests {
    private let home = URL(filePath: "/home/user", directoryHint: .isDirectory)
    private let file = URL(filePath: "/home/user/Kite/archive.zip")

    private func size(_ bytes: Int64, _ locale: String) -> String? {
        let info = FileInfo(url: file, isDirectory: false, size: bytes, modificationDate: nil)
        return FileDetail(info: info, locale: Locale(identifier: locale), home: home).size
    }

    @Test func englishUsesDecimalFileUnits() {
        #expect(size(1000, "en_US") == "1 kB")
        #expect(size(1_500_000, "en_US") == "1.5 MB")
    }

    @Test func vietnameseUsesItsDecimalSeparator() throws {
        let text = try #require(size(1_500_000, "vi_VN"))
        #expect(text.contains("1,5"))
        #expect(!text.contains("1.5"))
    }

    @Test func roundsLikeFinder() {
        #expect(size(18432, "en_US") == "18 kB")
    }

    @Test func foldersHaveNoSize() {
        let info = FileInfo(url: file, isDirectory: true, size: 4096, modificationDate: nil)
        #expect(FileDetail(info: info, home: home).size == nil)
    }
}
