import CoreKit
import Foundation
@testable import GitKit
import Testing

struct GitBranchListParserTests {
    /// One for-each-ref record: six NUL-terminated fields, then `\n`.
    private func record(_ fields: [String]) -> [UInt8] {
        fields.flatMap { Array($0.utf8) + [0] } + [UInt8(ascii: "\n")]
    }

    private func parse(_ bytes: [UInt8]) throws(GitError) -> [GitBranch] {
        try GitBranchListParser().parse(Data(bytes))
    }

    @Test func formatEndsEveryFieldWithNul() {
        #expect(GitBranchListParser.format == "%(refname)%00%(HEAD)%00%(upstream:short)%00%(committerdate:unix)%00"
            + "%(objectname:short)%00%(contents:subject)%00")
    }

    @Test func severalBranches() throws {
        let bytes = record(["refs/heads/main", "*", "origin/main", "1700000200", "abc1234", "Latest work"])
            + record(["refs/heads/feature/x", " ", "", "1700000100", "def5678", "Older"])
        let branches = try parse(bytes)
        #expect(branches == [
            GitBranch(
                name: "main", isCurrent: true, upstream: "origin/main",
                lastCommitDate: Date(timeIntervalSince1970: 1_700_000_200), subject: "Latest work", shortOID: "abc1234"
            ),
            GitBranch(
                name: "feature/x", isCurrent: false, upstream: nil,
                lastCommitDate: Date(timeIntervalSince1970: 1_700_000_100), subject: "Older", shortOID: "def5678"
            ),
        ])
        #expect(branches.map(\.id) == ["main", "feature/x"])
    }

    @Test func unicodeNameAndSubjectWithTabs() throws {
        let bytes = record(["refs/heads/tính-năng/ü", " ", "", "1", "0a1b2c3", "Sửa lỗi\tcột\tmới"])
        let branch = try #require(parse(bytes).first)
        #expect(branch.name == "tính-năng/ü")
        #expect(branch.subject == "Sửa lỗi\tcột\tmới")
    }

    @Test func emptySubjectAndNewlineInsideSubject() throws {
        let bytes = record(["refs/heads/a", " ", "", "5", "abc", ""])
            + record(["refs/heads/b", " ", "", "6", "abd", "line\nnext"])
        let branches = try parse(bytes)
        #expect(branches.map(\.subject) == ["", "line\nnext"])
    }

    @Test func emptyOutputIsNoBranches() throws {
        #expect(try parse([]).isEmpty)
    }

    static let malformed: [(String, [UInt8])] = [
        ("missing newline", Array(
            "refs/heads/a\0 \0\u{0}1\0abc\0s\0".utf8
        )),
        ("extra byte instead of newline", Array("refs/heads/a\0 \0\u{0}1\0abc\0s\0X".utf8)),
        ("too few fields", Array("refs/heads/a\0 \0\u{0}1\0abc\0\n".utf8)),
        ("missing prefix", Array("refs/tags/a\0 \0\u{0}1\0abc\0s\0\n".utf8)),
        ("empty name", Array("refs/heads/\0 \0\u{0}1\0abc\0s\0\n".utf8)),
        ("bad HEAD marker", Array("refs/heads/a\0+\0\u{0}1\0abc\0s\0\n".utf8)),
        ("bad date", Array("refs/heads/a\0 \0\u{0}soon\0abc\0s\0\n".utf8)),
        ("bad object name", Array("refs/heads/a\0 \0\u{0}1\0xyz\0s\0\n".utf8)),
        ("invalid UTF-8 name", Array("refs/heads/".utf8) + [0xFF] + Array("\0 \0\u{0}1\0abc\0s\0\n".utf8)),
    ]

    @Test(arguments: malformed)
    func malformedOutputFails(_ label: String, _ bytes: [UInt8]) {
        expectParseFailed(label) { _ = try parse(bytes) }
    }

    @Test func invalidUTF8SubjectIsDecodedLossily() throws {
        let bytes = Array("refs/heads/a\0 \0\u{0}1\0abc\0".utf8) + [0x61, 0xFF] + [0, UInt8(ascii: "\n")]
        #expect(try parse(bytes).first?.subject == "a\u{FFFD}")
    }
}
