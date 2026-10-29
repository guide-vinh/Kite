import CoreKit
import GitKit
import Testing

/// Paths are raw UTF-8 bytes: with `-z` git never quotes or escapes them.
struct GitStatusParserPathTests {
    private let parser = GitStatusParser()
    private typealias Fixture = PorcelainFixture

    private func untracked(_ path: String) -> GitFileChange {
        GitFileChange(
            path: path, originalPath: nil, indexStatus: .untracked,
            worktreeStatus: .untracked, kind: .untracked, isSubmodule: false
        )
    }

    /// `mkdir "my docs" && touch "my docs/a  b.txt"`, `git -c status.showUntrackedFiles=all status --porcelain=v2 -z`
    @Test func pathWithSpaces() throws {
        let status = try parser.parse(Fixture.data(["? my docs/a  b.txt"]))
        #expect(status.changes == [untracked("my docs/a  b.txt")])
    }

    /// `touch " leading space.txt"` then `git status --porcelain=v2 -z`
    @Test func pathWithLeadingSpace() throws {
        let status = try parser.parse(Fixture.data(["?  leading space.txt"]))
        #expect(status.changes == [untracked(" leading space.txt")])
    }

    /// `mkdir "tài liệu" && echo x > "tài liệu/ghi chú.md" && git add . && echo y >> "tài liệu/ghi chú.md"`
    /// then `git status --porcelain=v2 -z` (bytes are UTF-8; precomposed NFC as typed here).
    @Test func vietnameseDiacritics() throws {
        let path = "t\u{E0}i li\u{1EC7}u/ghi ch\u{FA}.md"
        let status = try parser.parse(Fixture.data([Fixture.ordinary("AM", path)]))
        let expected = GitFileChange(
            path: "tài liệu/ghi chú.md", originalPath: nil, indexStatus: .added,
            worktreeStatus: .modified, kind: .ordinary, isSubmodule: false
        )
        #expect(status.changes == [expected])
        #expect(Array(status.changes[0].path.utf8) == Array(path.utf8))
    }

    /// `touch "🚀 launch.txt"` then `git status --porcelain=v2 -z`
    @Test func emoji() throws {
        let status = try parser.parse(Fixture.data(["? 🚀 launch.txt"]))
        #expect(status.changes == [untracked("🚀 launch.txt")])
    }

    /// `touch "$(printf 'line1\nline2.txt')"` then `git status --porcelain=v2 -z`
    @Test func newlineInName() throws {
        let status = try parser.parse(Fixture.data(["? line1\nline2.txt", "? after.txt"]))
        #expect(status.changes == [untracked("line1\nline2.txt"), untracked("after.txt")])
    }

    /// `git mv "a\"b.txt" "tab\there.txt"`: with -z, quotes/tabs/backslashes are NOT escaped.
    @Test func specialCharactersAreNotUnquoted() throws {
        let record = Fixture.renamed("R.", score: "R100", "tab\there\\x.txt")
        let status = try parser.parse(Fixture.data([record, "a\"b.txt"]))
        #expect(status.changes.first?.path == "tab\there\\x.txt")
        #expect(status.changes.first?.originalPath == "a\"b.txt")
    }

    /// `touch "$(printf 'a \xcc\x81.txt')"` (space followed by a combining acute accent) then
    /// `git status --porcelain=v2 -z`: the field split is byte-based, so the accent stays in the path.
    @Test func pathStartingWithCombiningMark() throws {
        let path = "\u{301}x.txt"
        let status = try parser.parse(Fixture.data([Fixture.ordinary(".M", path)]))
        #expect(status.changes.first.map { Array($0.path.utf8) } == Array(path.utf8))
    }
}
