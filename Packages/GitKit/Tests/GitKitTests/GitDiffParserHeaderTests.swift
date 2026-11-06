import CoreKit
import Foundation
import GitKit
import Testing

/// Extended headers and file sections.
struct GitDiffParserHeaderTests {
    private typealias Fixture = DiffFixture

    @Test func emptyInputIsNoChanges() throws {
        #expect(try GitDiffParser().parse(Data()) == .noChanges)
    }

    @Test func renameWithSimilarityAndHunk() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/old name.txt b/new name.txt",
            "similarity index 90%",
            "rename from old name.txt",
            "rename to new name.txt",
            "index 1111111..2222222 100644",
            "--- a/old name.txt",
            "+++ b/new name.txt",
            "@@ -1 +1 @@", "-a", "+b",
        ]))
        #expect(diff.change == .renamed)
        #expect(diff.similarity == 90)
        #expect(diff.hunks.count == 1)
    }

    @Test func pureRenameHasNoHunks() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/a b/b", "similarity index 100%", "rename from a", "rename to b",
        ]))
        #expect(diff == GitFileDiff(change: .renamed, similarity: 100))
    }

    @Test func copy() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/a b/c", "similarity index 80%", "copy from a", "copy to c",
            "index 1111111..2222222 100644", "--- a/a", "+++ b/c", "@@ -1 +1 @@", "-x", "+y",
        ]))
        #expect(diff.change == .copied)
        #expect(diff.similarity == 80)
    }

    @Test func modeChangeOnly() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/run.sh b/run.sh",
            "old mode 100644",
            "new mode 100755",
        ]))
        #expect(diff == GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755"))
    }

    @Test func modeTypeChangeInOneSection() throws {
        let diff = try #require(try Fixture.fileDiff(["diff --git a/l b/l", "old mode 100644", "new mode 120000"]))
        #expect(diff.change == .typeChanged)
    }

    @Test func newFileMode() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/n.txt b/n.txt", "new file mode 100644", "index 0000000..2222222",
            "--- /dev/null", "+++ b/n.txt", "@@ -0,0 +1,2 @@", "+a", "+b",
        ]))
        #expect(diff.change == .added)
        #expect(diff.newMode == "100644")
        #expect(diff.oldMode == nil)
        #expect(diff.hunks.first?.lines == [Fixture.addition("a", 1), Fixture.addition("b", 2)])
    }

    @Test func deletedFileMode() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/d.txt b/d.txt", "deleted file mode 100755", "index 2222222..0000000",
            "--- a/d.txt", "+++ /dev/null", "@@ -1 +0,0 @@", "-gone",
        ]))
        #expect(diff.change == .deleted)
        #expect(diff.oldMode == "100755")
        #expect(diff.hunks.first?.lines == [Fixture.deletion("gone", 1)])
    }

    @Test func binary() throws {
        let diff = try #require(try Fixture.fileDiff([
            "diff --git a/i.png b/i.png", "index 1111111..2222222 100644", "Binary files a/i.png and b/i.png differ",
        ]))
        #expect(diff == GitFileDiff(change: .modified, isBinary: true))
    }

    @Test func quotedHeaderPathsAreIgnored() throws {
        let quoted = "\"a/new\\nline \\303\\274 x.txt\" \"b/new\\nline \\303\\274 x.txt\""
        let diff = try #require(try Fixture.fileDiff([
            "diff --git \(quoted)", "new file mode 100644", "index 0000000..2222222",
            "--- /dev/null", "+++ \"b/new\\nline \\303\\274 x.txt\"", "@@ -0,0 +1 @@", "+content",
        ]))
        #expect(diff.change == .added)
        #expect(diff.hunks.first?.lines == [Fixture.addition("content", 1)])
    }

    @Test func combinedDiffIsUnmerged() throws {
        #expect(try Fixture.parse(["diff --cc f.txt", "index 1,2..3", "@@@ -1,1 -1,1 +1,5 @@@", "++<<<<<<< ours"])
            == .unmerged)
        #expect(try Fixture.parse(["diff --combined f.txt"]) == .unmerged)
    }

    @Test func twoFileSectionsFail() {
        expectParseFailed("after hunk") {
            _ = try Fixture.parse(Fixture.header + ["@@ -1 +1 @@", "-a", "+b"] + Fixture.header + [
                "@@ -1 +1 @@",
                "-a",
                "+b",
            ])
        }
        expectParseFailed("header-only sections") {
            _ = try Fixture.parse(["diff --git a/x b/x", "old mode 100644", "new mode 100755", "diff --git a/y b/y"])
        }
    }

    @Test func malformedSectionsFail() {
        expectParseFailed("no diff --git") { _ = try Fixture.parse(["index 1..2", "@@ -1 +1 @@", "-a", "+b"]) }
        expectParseFailed("unknown header") { _ = try Fixture.parse(["diff --git a/x b/x", "frobnicate 1"]) }
        expectParseFailed("bad similarity") { _ = try Fixture.parse(["diff --git a/x b/y", "similarity index 101%"]) }
        expectParseFailed("bad mode") { _ = try Fixture.parse(["diff --git a/x b/x", "old mode 10064"]) }
        expectParseFailed("not newline-terminated") {
            _ = try GitDiffParser().parse(Data("diff --git a/x b/x".utf8))
        }
    }
}
