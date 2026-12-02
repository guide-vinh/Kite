import Foundation
@testable import Kite
import Testing

/// The `Chat` string table ships complete English and Vietnamese texts, and its formatted texts read in both.
struct ChatLocalizationTests {
    private static let en = Locale(identifier: "en_US")
    private static let vi = Locale(identifier: "vi_VN")

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Chat", ofType: "strings", inDirectory: nil, forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func everyEnglishKeyExistsInVietnameseTranslated() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(english.count == 59) // 42 (P3) + 17 around the view (P4: pane, toggle, footer, layout, panel).
        #expect(Set(english.keys) == Set(vietnamese.keys))
        let same = english.keys.filter { english[$0] == vietnamese[$0] }
        #expect(
            Set(same) == ["chat.list.label", "chat.pane.title", "chat.segment.terminal"],
            "only the feature's name and the Terminal segment stay as is"
        )
        #expect(english.allSatisfy { !$0.value.isEmpty && $0.value != $0.key })
    }

    @Test func formattedTextsInBothLanguages() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(ChatText.working(tool: "Bash", bundle: english, locale: Self.en) == "Working · Bash")
        #expect(ChatText.working(tool: "Bash", bundle: vietnamese, locale: Self.vi) == "Đang làm · Bash")
        #expect(ChatText.images(2, bytes: 38000, bundle: english, locale: Self.en) == "2 images · 38 kB")
        #expect(ChatText.images(1, bytes: 38000, bundle: vietnamese, locale: Self.vi).hasPrefix("ảnh · "))
        #expect(ChatText.thought(characters: 1234, bundle: english, locale: Self.en) == "Thought · 1,234 characters")
        #expect(ChatText.thought(characters: 0, bundle: vietnamese, locale: Self.vi) == "Đã suy nghĩ")
        #expect(ChatText.firstLines(12, bundle: vietnamese, locale: Self.vi) == "Đang hiện 12 dòng đầu")
        #expect(ChatText.unsupported("widget", bundle: english, locale: Self.en)
            == "Kite can't show this item yet (widget)")
        #expect(ChatText.truncated(bundle: english, locale: Self.en) == "Showing the last 64 MB of this conversation")
        #expect(ChatText.worked(milliseconds: 72000, bundle: english, locale: Self.en) == "Worked for 1m 12s")
    }
}
