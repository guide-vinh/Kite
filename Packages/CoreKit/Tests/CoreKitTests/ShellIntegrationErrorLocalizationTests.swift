@testable import CoreKit
import Foundation
import Testing

/// The shell integration install errors (FR-TERM-19): each key has a Vietnamese translation in CoreKit's
/// `TerminalErrors` catalog, and `errorDescription` resolves it through that catalog (`Bundle.module`, the process
/// language), as `TerminalError` and `TerminalScrollbackError` do, not through a literal.
struct ShellIntegrationErrorLocalizationTests {
    private static let table = "TerminalErrors"
    /// Returned by a lookup when the key is not in the table.
    private static let missing = "<missing>"
    private static let writeKey = "Kite could not write the shell integration files in “%@”."
    private static let readKey = "Kite could not read the shell integration script “%@”."
    private static let folderName = "kite-shell-integration"
    private static let scriptName = "zshrc"

    @Test(arguments: [writeKey, readKey])
    func vietnameseTranslationExistsAndDiffersFromEnglish(key: String) throws {
        let english = try Self.localized(key, language: "en")
        let vietnamese = try Self.localized(key, language: "vi")
        #expect(english == key)
        #expect(vietnamese != Self.missing)
        #expect(vietnamese != english)
        #expect(vietnamese.contains("%@"))
    }

    @Test func writeFailureReadsInVietnamese() throws {
        let vietnamese = try Self.localized(Self.writeKey, language: "vi")
        #expect(vietnamese == "Kite không ghi được các tệp tích hợp shell vào “%@”.")
    }

    @Test func descriptionResolvesThroughCoreKitsCatalog() {
        let folder = FileManager.default.temporaryDirectory.appending(path: Self.folderName)
        let cases: [(ShellIntegrationError, String, String)] = [
            (.cannotWrite(folder: folder), Self.writeKey, Self.folderName),
            (.scriptUnavailable(Self.scriptName), Self.readKey, Self.scriptName),
        ]
        for (error, key, name) in cases {
            let format = Bundle.module.localizedString(forKey: key, value: Self.missing, table: Self.table)
            #expect(format != Self.missing)
            #expect(error.errorDescription == String(format: format, name))
        }
    }

    private static func localized(_ key: String, language: String) throws -> String {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        return bundle.localizedString(forKey: key, value: missing, table: table)
    }
}
