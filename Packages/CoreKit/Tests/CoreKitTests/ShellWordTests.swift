@testable import CoreKit
import Foundation
import Testing

struct ShellWordTests {
    @Test(arguments: ["Kite", "agent-tong", "my_app.v2", "/tmp/a-b/c", "a@b%c+d=e:f,g"])
    func safeWordsAreTypedAsIs(word: String) {
        #expect(ShellWord.quoted(word) == word)
    }

    @Test func spacesAreSingleQuoted() {
        #expect(ShellWord.quoted("My Project") == "'My Project'")
    }

    @Test func vietnameseIsSingleQuoted() {
        #expect(ShellWord.quoted("Dự án") == "'Dự án'")
    }

    @Test func aSingleQuoteIsClosedEscapedAndReopened() {
        #expect(ShellWord.quoted("it's") == "'it'\\''s'")
    }

    @Test(arguments: ["$HOME", "`id`", "$(id)", "a!b", "*", "~/x", "a;b", "a\"b"])
    func shellSyntaxIsSingleQuoted(word: String) {
        #expect(ShellWord.quoted(word) == "'\(word)'")
    }

    /// zsh expands a leading `=` (`=ls` is `/bin/ls`) and old fish a leading `%`: such words are quoted, while the
    /// same characters later in a word stay unquoted (SECFIX 3).
    @Test(arguments: ["=ls", "=", "%self", "%1", "=a:b"])
    func expandingLeadingCharactersAreQuoted(word: String) {
        #expect(ShellWord.quoted(word) == "'\(word)'")
    }

    @Test(arguments: ["~", "~user/x", "a{b,c}", "a[1]", "a?", "#x", "a&b", "a|b", "(a)", "<a", "a^b", "a b"])
    func otherShellSpecialsAreQuoted(word: String) {
        #expect(ShellWord.quoted(word) == "'\(word)'")
    }

    @Test(arguments: ["a\nb", "a\rb", "a\tb", "\u{1B}[0m", "a\u{7F}", "\u{0}"])
    func controlCharactersAreRefused(word: String) {
        #expect(ShellWord.quoted(word) == nil)
    }

    @Test func anEmptyWordIsRefused() {
        #expect(ShellWord.quoted("") == nil)
    }

    /// Fish reads `\'` and `\\` as escapes inside single quotes (review 52 #1): a backslash is never typed.
    @Test(arguments: ["a\\b", "a\\'b", "foo\\", "x\\';rm -rf ~;#"])
    func aBackslashIsRefused(word: String) {
        #expect(ShellWord.quoted(word) == nil)
    }
}
