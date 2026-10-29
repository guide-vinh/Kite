import CoreKit
import Foundation
import GitKit
import Testing

/// Malformed input is never produced by git itself; these fixtures are hand-made corruptions of
/// `git status --porcelain=v2 -z --branch` output (e.g. truncated reads).
struct GitStatusParserMalformedTests {
    private let parser = GitStatusParser()
    private typealias Fixture = PorcelainFixture

    private func expectParseFailure(_ data: Data, detail: String) {
        #expect(throws: GitError.parseFailed(detail: detail)) {
            try parser.parse(data)
        }
    }

    @Test func unknownRecordType() {
        expectParseFailure(Fixture.data(["x something"]), detail: "unknown record type")
    }

    @Test func recordTypeWithoutSeparator() {
        expectParseFailure(Fixture.data(["?"]), detail: "unknown record type")
    }

    @Test func tooFewFields() {
        expectParseFailure(Fixture.data(["1 .M N... 100644 100644 100644 \(Fixture.oid)"]), detail: "too few fields")
    }

    @Test func emptyPath() {
        expectParseFailure(Fixture.data(["? "]), detail: "too few fields")
    }

    @Test func badXYCharacter() {
        expectParseFailure(Fixture.data([Fixture.ordinary(".X", "a.txt")]), detail: "bad XY character")
    }

    @Test func badXYLength() {
        expectParseFailure(Fixture.data([Fixture.ordinary("MMM", "a.txt")]), detail: "bad XY field")
    }

    @Test func badSubmoduleField() {
        expectParseFailure(Fixture.data([Fixture.ordinary(".M", "a.txt", sub: "X...")]), detail: "bad submodule field")
        expectParseFailure(Fixture.data([Fixture.ordinary(".M", "a.txt", sub: "N..")]), detail: "bad submodule field")
    }

    @Test(arguments: ["X100", "R", "Rabc", "R-1", "R+5", "R101", "R1000", "C", "C7a", "R99999999999999999999"])
    func badRenameScore(_ score: String) {
        let data = Fixture.data([Fixture.renamed("R.", score: score, "new.txt"), "old.txt"])
        expectParseFailure(data, detail: "bad rename score")
    }

    @Test func renameMissingOriginalPath() {
        let data = Fixture.data([Fixture.renamed("R.", score: "R100", "new.txt")])
        expectParseFailure(data, detail: "missing original path")
    }

    @Test(arguments: ["+2", "+2 -1 +3", "2 1", "+a -1", "+-2 -1", "+2 --1", "+ -1", "+2  -1"])
    func badAheadBehind(_ value: String) {
        expectParseFailure(Fixture.data(Fixture.mainHeaders + ["# branch.ab \(value)"]), detail: "bad branch.ab")
    }

    @Test func missingTrailingNul() {
        expectParseFailure(Data("? a.txt".utf8), detail: "missing trailing NUL")
    }

    @Test func emptyEntryBetweenNuls() {
        expectParseFailure(Data("? a.txt\0\0? b.txt\0".utf8), detail: "empty entry")
    }

    /// 0xC3 0x28 is an invalid two-byte UTF-8 sequence.
    @Test func invalidUTF8InPath() {
        var bytes = Array("? bad".utf8)
        bytes += [0xC3, 0x28, 0x00]
        expectParseFailure(Data(bytes), detail: "invalid UTF-8")
    }

    @Test func invalidUTF8InOriginalPath() {
        var bytes = Array((Fixture.renamed("R.", score: "R100", "new.txt") + "\0old").utf8)
        bytes += [0xFF, 0x00]
        expectParseFailure(Data(bytes), detail: "invalid UTF-8")
    }

    @Test func onlyOneOfOidAndHead() {
        expectParseFailure(Fixture.data(["# branch.oid \(Fixture.oid)"]), detail: "incomplete branch headers")
        expectParseFailure(Fixture.data(["# branch.head main"]), detail: "incomplete branch headers")
    }

    @Test func upstreamWithoutOidAndHead() {
        expectParseFailure(Fixture.data(["# branch.upstream origin/main"]), detail: "incomplete branch headers")
        expectParseFailure(Fixture.data(["# branch.ab +0 -0"]), detail: "incomplete branch headers")
    }

    @Test func initialOidWithDetachedHead() {
        let data = Fixture.data(["# branch.oid (initial)", "# branch.head (detached)"])
        expectParseFailure(data, detail: "detached head without commits")
    }

    @Test func branchHeaderWithoutValue() {
        expectParseFailure(Fixture.data(["# branch.head"]), detail: "branch header without value")
    }
}
