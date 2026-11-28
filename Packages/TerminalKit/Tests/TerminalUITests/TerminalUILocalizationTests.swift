import CoreKit
import Foundation
@testable import TerminalUI
import Testing

/// The `TerminalUI` strings table (moved from the App's `Terminal` table in TEMB step 2): English and Vietnamese.
struct TerminalUILocalizationTests {
    private static let tableName = "TerminalUI"
    private static let languages = ["en", "vi"]

    private func table(for language: String) throws -> [String: String] {
        let path = try #require(TerminalUIResources.bundle.path(
            forResource: Self.tableName,
            ofType: "strings",
            inDirectory: nil,
            forLocalization: language
        ))
        return try #require(NSDictionary(contentsOfFile: path) as? [String: String])
    }

    @Test func vietnameseTableHasEveryEnglishKey() throws {
        let english = try table(for: "en")
        let vietnamese = try table(for: "vi")
        #expect(!english.isEmpty)
        #expect(Set(english.keys) == Set(vietnamese.keys))
        for (key, value) in vietnamese {
            #expect(!value.isEmpty, "empty vi value for \(key)")
        }
    }

    @Test func exitFormatsKeepTheirArgument() throws {
        for language in Self.languages {
            let strings = try table(for: language)
            #expect(try #require(strings["terminal.exit.code %lld"]).contains("%lld"))
            #expect(try #require(strings["terminal.exit.signal %lld"]).contains("%lld"))
        }
    }

    @Test func exitTextsDifferPerKind() {
        let texts = [TerminalExitStatus.exited(1), .signaled(1), .unknown].map(TerminalExitText.message(for:))
        #expect(Set(texts).count == 3)
        #expect(texts.allSatisfy { !$0.hasPrefix("terminal.exit.") })
    }

    @Test func panelErrorMessages() throws {
        let start = TerminalPanelError.start(.noUsableShell)
        #expect(start.errorDescription == TerminalError.noUsableShell.errorDescription)
        let unsupported = try #require(TerminalPanelError.unsupportedView.errorDescription)
        let key = "terminal.error.unsupportedView"
        // Either language, depending on the machine's preferred language; never the raw key.
        let translations = try Self.languages.compactMap { try table(for: $0)[key] }
        #expect(translations.count == 2)
        #expect(translations.contains(unsupported))
    }

    /// The tab's error follows the view's locale, not the process's (RV-REL3 follow-up): Vietnamese text from both
    /// TerminalUI's own table and CoreKit's, while the test process runs in English.
    @Test func panelErrorsFollowTheGivenLocale() throws {
        let vietnamese = Locale(identifier: "vi")
        let english = Locale(identifier: "en")
        let unsupported = TerminalPanelError.unsupportedView
        #expect(unsupported.message(locale: vietnamese) == "Không thể hiển thị khung terminal.")
        #expect(unsupported.message(locale: english) == unsupported.errorDescription)
        let start = TerminalPanelError.start(.noUsableShell)
        #expect(start.message(locale: vietnamese) == TerminalError.noUsableShell.message(locale: vietnamese))
        #expect(start.message(locale: vietnamese) != start.errorDescription)
    }
}
