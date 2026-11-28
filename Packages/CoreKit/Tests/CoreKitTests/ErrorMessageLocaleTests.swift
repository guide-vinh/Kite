@testable import CoreKit
import Foundation
import Testing

/// `message(locale:)` of the errors a view shows takes the view's language, not the process's (RV-REL3): the
/// Vietnamese locale reads CoreKit's Vietnamese table even while the test process runs in English, and back.
struct ErrorMessageLocaleTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let english = Locale(identifier: "en")
    private static let folder = FileManager.default.temporaryDirectory.appending(path: "kite-shell-integration")

    @Test func shellIntegrationErrorFollowsTheGivenLocale() {
        let error = ShellIntegrationError.cannotWrite(folder: Self.folder)
        #expect(error.message(locale: Self.vietnamese)
            == "Kite không ghi được các tệp tích hợp shell vào “kite-shell-integration”.")
        #expect(error.message(locale: Self.english)
            == "Kite could not write the shell integration files in “kite-shell-integration”.")
    }

    @Test func unreadableScriptFollowsTheGivenLocale() {
        let error = ShellIntegrationError.scriptUnavailable("zshrc")
        let vietnamese = error.message(locale: Self.vietnamese)
        #expect(vietnamese.contains("zshrc"))
        #expect(vietnamese != error.message(locale: Self.english))
        #expect(error.message(locale: Self.english) == "Kite could not read the shell integration script “zshrc”.")
    }

    @Test func aiSessionCommandErrorFollowsTheGivenLocale() {
        let error = AISessionCommandError.containsControlCharacter
        let english = "The AI session command cannot contain line breaks, tabs or other control characters."
        #expect(error.message(locale: Self.english) == english)
        let vietnamese = error.message(locale: Self.vietnamese)
        #expect(!vietnamese.isEmpty)
        #expect(vietnamese != english)
    }

    @Test func commandHistoryErrorFollowsTheGivenLocale() {
        for error in [CommandHistoryError.unreadable, .cannotWrite, .cannotDelete] {
            let english = error.message(locale: Self.english)
            #expect(english.hasPrefix("Kite could not"))
            #expect(error.message(locale: Self.vietnamese).hasPrefix("Kite không"))
        }
    }

    /// A language CoreKit has no table for falls back to the module, as `localizedDescription` does.
    @Test func unknownLanguageFallsBackToTheProcessLanguage() {
        let error = AISessionCommandError.containsControlCharacter
        #expect(error.message(locale: Locale(identifier: "xx")) == error.errorDescription)
    }
}
