import CoreKit
import Foundation
@testable import Kite
import Testing

struct TerminalLocalizationTests {
    private func table(for language: String) throws -> [String: String] {
        let path = try #require(Bundle.main.path(
            forResource: "Terminal",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func vietnameseTerminalTableHasEveryEnglishKey() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(english.count >= 17)
        #expect(Set(english.keys).subtracting(vietnamese.keys).isEmpty)
        for (key, value) in vietnamese {
            #expect(!value.isEmpty, "empty vi value for \(key)")
        }
    }

    @Test func runningDotLabelIsLocalized() throws {
        #expect(try table(for: "en")["terminal.tab.running"] == "Running")
        #expect(try table(for: "vi")["terminal.tab.running"] == "Đang chạy")
    }

    @Test func exitFormatsKeepTheirArgument() throws {
        for language in ["en", "vi"] {
            let strings = try table(for: language)
            #expect(try #require(strings["terminal.exit.code %lld"]).contains("%lld"))
            #expect(try #require(strings["terminal.exit.signal %lld"]).contains("%lld"))
        }
    }

    @Test func panelErrorMessages() throws {
        let start = TerminalPanelError.start(.noUsableShell)
        #expect(start.errorDescription == TerminalError.noUsableShell.errorDescription)
        let unsupported = try #require(TerminalPanelError.unsupportedView.errorDescription)
        let key = "terminal.error.unsupportedView"
        // Either language, depending on the machine's preferred language; never the raw key.
        let translations = try ["en", "vi"].compactMap { try table(for: $0)[key] }
        #expect(translations.count == 2)
        #expect(translations.contains(unsupported))
    }

    @Test func bottomPanelPlaceholderKeysAreGone() throws {
        let path = try #require(Bundle.main.path(
            forResource: "Localizable",
            ofType: "strings",
            inDirectory: nil,
            forLocalization: "en"
        ))
        let strings = try #require(NSDictionary(contentsOfFile: path) as? [String: String])
        #expect(strings["workspace.bottom.title"] == nil)
        #expect(strings["workspace.bottom.empty"] == nil)
    }
}
