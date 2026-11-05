import CoreKit
import Foundation
import GitKit
import Testing

/// File names need not be valid UTF-8 (e.g. Latin-1 names from an old archive, on file systems that allow it).
/// With `-z` git reports the raw bytes; the parser keeps them exactly and decodes a lossy display string.
struct GitStatusParserInvalidUTF8Tests {
    private let parser = GitStatusParser()
    private typealias Fixture = PorcelainFixture

    /// `bad` + 0xC3 0x28 (an invalid two-byte sequence) + `.txt`.
    private static let invalidPath: [UInt8] = Array("bad".utf8) + [0xC3, 0x28] + Array(".txt".utf8)
    /// `old` + 0xFF (never valid in UTF-8) + `.txt`.
    private static let invalidOriginal: [UInt8] = Array("old".utf8) + [0xFF] + Array(".txt".utf8)
    private static let replacement = "\u{FFFD}"

    private func expectRawPath(_ change: GitFileChange?, _ bytes: [UInt8]) {
        #expect(change?.pathBytes == bytes)
        #expect(change?.path.contains(Self.replacement) == true)
        #expect(change?.path == String(decoding: bytes, as: UTF8.self))
    }

    @Test func ordinaryEntry() throws {
        let entry = Fixture.entry(Fixture.ordinary(".M", ""), path: Self.invalidPath)
        let status = try parser.parse(Fixture.data(bytes: [entry]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.worktreeStatus == .modified)
        #expect(status.changes.first?.originalPathBytes == nil)
    }

    @Test func untrackedEntry() throws {
        let status = try parser.parse(Fixture.data(bytes: [Fixture.entry("? ", path: Self.invalidPath)]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.kind == .untracked)
    }

    @Test func ignoredEntry() throws {
        let status = try parser.parse(Fixture.data(bytes: [Fixture.entry("! ", path: Self.invalidPath)]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.kind == .ignored)
    }

    @Test func unmergedEntry() throws {
        let entry = Fixture.entry(Fixture.unmerged("UU", ""), path: Self.invalidPath)
        let status = try parser.parse(Fixture.data(bytes: [entry]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.kind == .unmerged)
    }

    @Test func renameWithInvalidNewPath() throws {
        let record = Fixture.entry(Fixture.renamed("R.", score: "R100", ""), path: Self.invalidPath)
        let status = try parser.parse(Fixture.data(bytes: [record, Array("old.txt".utf8)]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.originalPath == "old.txt")
        #expect(status.changes.first?.originalPathBytes == Array("old.txt".utf8))
    }

    @Test func renameWithInvalidOriginalPath() throws {
        let record = Array(Fixture.renamed("R.", score: "R100", "new.txt").utf8)
        let status = try parser.parse(Fixture.data(bytes: [record, Self.invalidOriginal]))
        let change = try #require(status.changes.first)
        #expect(change.path == "new.txt")
        #expect(change.pathBytes == Array("new.txt".utf8))
        #expect(change.originalPathBytes == Self.invalidOriginal)
        #expect(change.originalPath == "old\u{FFFD}.txt")
    }

    @Test func renameWithBothPathsInvalid() throws {
        let record = Fixture.entry(Fixture.renamed("R.", score: "R100", ""), path: Self.invalidPath)
        let status = try parser.parse(Fixture.data(bytes: [record, Self.invalidOriginal]))
        expectRawPath(status.changes.first, Self.invalidPath)
        #expect(status.changes.first?.originalPathBytes == Self.invalidOriginal)
        #expect(status.changes.first?.originalPath?.contains(Self.replacement) == true)
    }

    /// One bad name no longer fails the whole status: the valid entries around it are still returned.
    @Test func otherEntriesAreStillReturned() throws {
        let entries = Fixture.mainHeaders.map { Array($0.utf8) } + [
            Array(Fixture.ordinary(".M", "before.txt").utf8),
            Fixture.entry("? ", path: Self.invalidPath),
            Array("? after.txt".utf8),
        ]
        let status = try parser.parse(Fixture.data(bytes: entries))
        #expect(status.changes.map(\.path) == [
            "before.txt", String(decoding: Self.invalidPath, as: UTF8.self), "after.txt",
        ])
        #expect(status.changes[1].pathBytes == Self.invalidPath)
        #expect(status.branch?.head == .branch(name: "main", oid: Fixture.oid))
    }

    /// Two different invalid names that decode to the same display string stay distinct values.
    @Test func differentBytesWithSameDisplayAreNotEqual() throws {
        let other: [UInt8] = Array("bad".utf8) + [0xC4, 0x28] + Array(".txt".utf8)
        let status = try parser.parse(Fixture.data(bytes: [
            Fixture.entry("? ", path: Self.invalidPath), Fixture.entry("? ", path: other),
        ]))
        #expect(status.changes.count == 2)
        #expect(status.changes[0].path == status.changes[1].path)
        #expect(status.changes[0] != status.changes[1])
    }

    /// Valid UTF-8 names (spaces, Vietnamese, newline) keep their exact string, and the bytes are its UTF-8.
    @Test(arguments: ["my docs/a  b.txt", "t\u{E0}i li\u{1EC7}u/ghi ch\u{FA}.md", "line1\nline2.txt"])
    func validPathsAreUnchanged(_ path: String) throws {
        let status = try parser.parse(Fixture.data(["? \(path)"]))
        let change = try #require(status.changes.first)
        #expect(change.path == path)
        #expect(change.pathBytes == Array(path.utf8))
        #expect(change == .untracked(path))
    }

    /// Headers stay strict: an invalid branch name is still a parse failure.
    @Test func invalidUTF8InBranchHeaderStillFails() {
        let head = Array("# branch.head bad".utf8) + [0xC3, 0x28]
        let data = Fixture.data(bytes: [Array("# branch.oid \(Fixture.oid)".utf8), head])
        #expect(throws: GitError.parseFailed(detail: "invalid UTF-8")) {
            try parser.parse(data)
        }
    }
}
