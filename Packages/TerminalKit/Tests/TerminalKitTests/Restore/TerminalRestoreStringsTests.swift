import CoreKit
import Foundation
@testable import TerminalKit
import Testing

/// The restored tab's separator (brief 49 Peer 5, FR-TERM-25) in English and Vietnamese, from the built bundle, and the
/// bytes both engines feed with it.
struct TerminalRestoreStringsTests {
    /// 11 Nov 2026, 09:41 UTC.
    private static let date = Date(timeIntervalSince1970: 1_794_390_060)

    private static func bundle(_ language: String) throws -> Bundle {
        let path = try #require(TerminalPasteStrings.bundle.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test func englishAndVietnameseSeparators() throws {
        let english = Locale(identifier: "en_US")
        let vietnamese = Locale(identifier: "vi_VN")
        let enBundle = try Self.bundle("en")
        let viBundle = try Self.bundle("vi")
        let en = TerminalRestoreStrings.separator(savedAt: Self.date, locale: english, bundle: enBundle)
        let vi = TerminalRestoreStrings.separator(savedAt: Self.date, locale: vietnamese, bundle: viBundle)
        #expect(en.hasPrefix("Restored "))
        #expect(vi.hasPrefix("Đã khôi phục "))
        #expect(!en.contains("%"))
        #expect(!vi.contains("%"))
        #expect(en.contains("2026"))
        #expect(vi.contains("2026"))
    }

    @Test func theDateIsFormattedForTheLocale() throws {
        let english = Locale(identifier: "en_US")
        let bundle = try Self.bundle("en")
        let label = TerminalRestoreStrings.separator(savedAt: Self.date, locale: english, bundle: bundle)
        let local = Self.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(english))
        #expect(label == "Restored \(local)")
    }

    @Test func fedBytesCarryTheLocalizedSeparator() throws {
        let vietnamese = Locale(identifier: "vi_VN")
        let bundle = try Self.bundle("vi")
        let bytes = TerminalRestoredScrollback.bytes(
            for: TerminalSavedScrollback(text: "xin chào", savedAt: Self.date), locale: vietnamese, bundle: bundle
        )
        let when = Self.date.formatted(Date.FormatStyle(date: .abbreviated, time: .shortened).locale(vietnamese))
        let text = String(decoding: bytes, as: UTF8.self)
        #expect(text.hasPrefix("xin chào\r\n\u{1B}[2mĐã khôi phục "))
        #expect(text.hasSuffix("\u{1B}[0m\r\n"))
        #expect(text.contains(when), "dated with the save time")
        #expect(TerminalRestoredScrollback.bytes(for: nil, locale: vietnamese).isEmpty)
        let empty = TerminalSavedScrollback(text: "", savedAt: Self.date)
        #expect(TerminalRestoredScrollback.bytes(for: empty, locale: vietnamese).isEmpty)
    }
}
