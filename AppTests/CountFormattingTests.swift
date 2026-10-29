import CoreKit
import Foundation
@testable import Kite
import Testing

/// Counts are formatted per locale and inserted by the string catalog (no `String(format:)`); each test passes the
/// language table and locale explicitly.
struct CountFormattingTests {
    private let english = Locale(identifier: "en_US")
    private let vietnamese = Locale(identifier: "vi_VN")

    @Test func largeCountUsesTheLocaleGroupingSeparator() {
        #expect(CountFormatting.text(1234, locale: english) == "1,234")
        #expect(CountFormatting.text(1234, locale: vietnamese) == "1.234")
        #expect(CountFormatting.text(9, locale: vietnamese) == "9")
    }

    @Test func changesTabTitleInEnglish() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        #expect(ChangesTabTitle.text(count: 9, bundle: bundle, locale: english) == "Changes (9)")
        #expect(ChangesTabTitle.text(count: 1234, bundle: bundle, locale: english) == "Changes (1,234)")
    }

    @Test func changesTabTitleInVietnamese() throws {
        let bundle = try LocalizationBundle.bundle(for: "vi")
        #expect(ChangesTabTitle.text(count: 9, bundle: bundle, locale: vietnamese) == "Thay đổi (9)")
        #expect(ChangesTabTitle.text(count: 1234, bundle: bundle, locale: vietnamese) == "Thay đổi (1.234)")
    }

    @Test func changesTabTitleHasNoCountWhenNothingChanged() throws {
        let en = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(ChangesTabTitle.text(count: 0, bundle: en, locale: english) == "Changes")
        #expect(ChangesTabTitle.text(count: 0, bundle: vi, locale: vietnamese) == "Thay đổi")
    }

    @Test func aheadBehindFollowsTheLocale() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let counts = GitAheadBehind(ahead: 2, behind: 1500)
        #expect(AheadBehindText.text(counts, bundle: bundle, locale: english) == "↑2 ↓1,500")
        #expect(AheadBehindText.text(counts, bundle: bundle, locale: vietnamese) == "↑2 ↓1.500")
    }
}
