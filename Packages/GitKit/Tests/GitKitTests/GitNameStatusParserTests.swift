import CoreKit
@testable import GitKit
import Testing

/// `GitNameStatusParser` against fixture `git diff-tree -r -z --name-status` output.
struct GitNameStatusParserTests {
    private func parse(_ fields: [String]) throws -> [GitSessionChange] {
        try GitNameStatusParser.parse(fields.flatMap { Array($0.utf8) + [0] })
    }

    private func path(_ text: String) -> GitRepositoryPath {
        GitRepositoryPath(text)
    }

    @Test func emptyOutputIsNoChanges() throws {
        #expect(try GitNameStatusParser.parse([]).isEmpty)
    }

    @Test func everyStatusLetter() throws {
        let changes = try parse([
            "A", "added.txt", "M", "modified.txt", "D", "deleted.txt", "T", "link",
            "R100", "old.txt", "new.txt", "C075", "source.txt", "copy.txt",
        ])
        #expect(changes == [
            GitSessionChange(path: path("added.txt"), kind: .added),
            GitSessionChange(path: path("modified.txt"), kind: .modified),
            GitSessionChange(path: path("deleted.txt"), kind: .deleted),
            GitSessionChange(path: path("link"), kind: .typeChanged),
            GitSessionChange(path: path("new.txt"), originalPath: path("old.txt"), kind: .renamed),
            GitSessionChange(path: path("copy.txt"), originalPath: path("source.txt"), kind: .copied),
        ])
    }

    @Test func scoresOfAnyWidthAndDissimilarityOnModify() throws {
        let changes = try parse(["R5", "a", "b", "R", "c", "d", "M087", "e"])
        #expect(changes.map(\.kind) == [.renamed, .renamed, .modified])
    }

    @Test func namesWithSpacesUnicodeAndNewlines() throws {
        let changes = try parse([
            "M", "folder with space/file name.txt", "A", "tiếng việt/ảnh.png", "R096", "line\nbreak", "tab\there",
        ])
        #expect(changes == [
            GitSessionChange(path: path("folder with space/file name.txt"), kind: .modified),
            GitSessionChange(path: path("tiếng việt/ảnh.png"), kind: .added),
            GitSessionChange(path: path("tab\there"), originalPath: path("line\nbreak"), kind: .renamed),
        ])
    }

    @Test func nonUTF8PathKeepsItsBytes() throws {
        let bytes: [UInt8] = Array("M".utf8) + [0, 0x66, 0xFF, 0x6F, 0]
        #expect(try GitNameStatusParser.parse(bytes) == [
            GitSessionChange(path: GitRepositoryPath(bytes: [0x66, 0xFF, 0x6F]), kind: .modified),
        ])
    }

    @Test func malformedInputFails() {
        let cases: [(String, [UInt8])] = [
            ("missing trailing NUL", Array("M\u{0}a".utf8)),
            ("missing path", Array("M\u{0}".utf8)),
            ("rename without destination", Array("R100\u{0}old\u{0}".utf8)),
            ("unknown letter", Array("X\u{0}a\u{0}".utf8)),
            ("unmerged letter", Array("U\u{0}a\u{0}".utf8)),
            ("lowercase letter", Array("m\u{0}a\u{0}".utf8)),
            ("non-digit score", Array("R1a\u{0}a\u{0}b\u{0}".utf8)),
            ("too long score", Array("R1000\u{0}a\u{0}b\u{0}".utf8)),
            ("empty path", Array("M\u{0}\u{0}".utf8)),
            ("tab-separated human format", Array("M\ta\n".utf8)),
        ]
        for (label, bytes) in cases {
            expectParseFailed(label) { _ = try GitNameStatusParser.parse(bytes) }
        }
    }
}
