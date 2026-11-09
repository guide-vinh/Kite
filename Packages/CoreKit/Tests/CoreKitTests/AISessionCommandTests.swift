@testable import CoreKit
import Foundation
import Testing

struct AISessionCommandTests {
    private static let escape = "\u{1B}"
    private static let delete = "\u{7F}"

    @Test func defaultCommandIsClaude() {
        #expect(AISessionCommand.defaultCommand == "claude")
    }

    @Test(arguments: ["", " ", "   ", "\u{00A0}\u{3000}"])
    func emptyOrWhitespaceValueIsTheDefault(value: String) throws {
        #expect(try AISessionCommand(settingsValue: value).line == AISessionCommand.defaultCommand)
    }

    @Test func aChangedValueIsKeptWithItsArguments() throws {
        #expect(try AISessionCommand(settingsValue: "kite-tool --plan fast").line == "kite-tool --plan fast")
    }

    @Test func surroundingSpacesAreRemoved() throws {
        #expect(try AISessionCommand(settingsValue: "  kite-tool ").line == "kite-tool")
    }

    @Test(arguments: [
        "kite-tool\n", "\nkite-tool", "kite\ntool", "kite\rtool", "kite\ttool", "\tkite-tool",
        "kite\(escape)tool", "kite\(delete)tool", "\u{0}", "kite\u{85}tool",
    ])
    func controlCharactersAreRejected(value: String) {
        #expect(throws: AISessionCommandError.containsControlCharacter) {
            _ = try AISessionCommand(settingsValue: value)
        }
    }

    @Test func aControlCharacterInAWhitespaceValueIsRejected() {
        #expect(throws: AISessionCommandError.containsControlCharacter) {
            _ = try AISessionCommand(settingsValue: "  \n  ")
        }
    }

    @Test(arguments: [
        ("kite-tool", "kite-tool"),
        ("kite-tool --plan fast", "kite-tool"),
        ("/usr/local/kite-tool --flag", "/usr/local/kite-tool"),
        ("bin/kite-tool", "bin/kite-tool"),
        ("./kite-tool", "./kite-tool"),
        ("kite.tool-1_2+x:y@z,w", "kite.tool-1_2+x:y@z,w"),
        ("công-cụ", "công-cụ"),
    ] as [(String, String)])
    func aPlainFirstWordIsCheckedByName(value: String, expected: String) throws {
        #expect(try AISessionCommand(settingsValue: value).toolNameToCheck == expected)
    }

    @Test(arguments: [
        "FOO=1 kite-tool", "A=b", "~/bin/kite-tool", "$TOOL", "${TOOL} --flag", "`kite-tool`", "$(kite-tool)",
        "\"kite tool\"", "'kite tool'", "kite\\tool", "kite|tool", "kite&", "kite;tool", "kite>out", "kite<in",
        "(kite-tool)", "{kite-tool", "kite*", "kite?", "[kite]", "#kite", "%1", "!!", "^kite",
    ])
    func aFirstWordWithShellSyntaxIsNotChecked(value: String) throws {
        #expect(try AISessionCommand(settingsValue: value).toolNameToCheck == nil)
    }

    @Test func shellSyntaxAfterTheFirstWordDoesNotMatter() throws {
        #expect(try AISessionCommand(settingsValue: "kite-tool | less").toolNameToCheck == "kite-tool")
    }

    @Test func theErrorHasAMessage() {
        #expect(AISessionCommandError.containsControlCharacter.errorDescription?.isEmpty == false)
    }

    @Test func theMessageIsLocalizedInVietnamese() throws {
        let path = try #require(Bundle.module.path(forResource: "vi", ofType: "lproj"))
        let bundle = try #require(Bundle(path: path))
        let key = "The AI session command cannot contain line breaks, tabs or other control characters."
        let message = bundle.localizedString(forKey: key, value: nil, table: "TerminalErrors")
        #expect(message != key)
    }
}
