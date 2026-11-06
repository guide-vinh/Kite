import CoreKit
import Foundation
import GitKit
import Testing

/// A type change (file ↔ symlink): git prints a delete section followed by an add section for the one path.
struct GitDiffParserTypeChangeTests {
    private typealias Fixture = DiffFixture

    private static func deletedSection(mode: String, _ body: [String]) -> [String] {
        ["diff --git a/l b/l", "deleted file mode \(mode)", "index 1111111..0000000", "--- a/l", "+++ /dev/null"]
            + body
    }

    private static func addedSection(mode: String, _ body: [String]) -> [String] {
        ["diff --git a/l b/l", "new file mode \(mode)", "index 0000000..2222222", "--- /dev/null", "+++ b/l"] + body
    }

    @Test func fileToSymlinkIsOneTypeChange() throws {
        let diff = try #require(try Fixture.fileDiff(
            Self.deletedSection(mode: "100644", ["@@ -1 +0,0 @@", "-target"])
                + Self.addedSection(mode: "120000", ["@@ -0,0 +1 @@", "+README.md", "\\ No newline at end of file"])
        ))

        var link = Fixture.addition("README.md", 1)
        link.isMissingFinalNewline = true
        #expect(diff == GitFileDiff(
            change: .typeChanged, oldMode: "100644", newMode: "120000",
            hunks: [
                GitDiffHunk(
                    oldStart: 1, oldCount: 1, newStart: 0, newCount: 0, heading: "",
                    lines: [Fixture.deletion("target", 1)]
                ),
                GitDiffHunk(oldStart: 0, oldCount: 0, newStart: 1, newCount: 1, heading: "", lines: [link]),
            ]
        ))
    }

    @Test func symlinkToFileIsOneTypeChange() throws {
        let diff = try #require(try Fixture.fileDiff(
            Self.deletedSection(mode: "120000", ["@@ -1 +0,0 @@", "-README.md", "\\ No newline at end of file"])
                + Self.addedSection(mode: "100755", ["@@ -0,0 +1,2 @@", "+a", "+b"])
        ))

        #expect(diff.change == .typeChanged)
        #expect(diff.oldMode == "120000")
        #expect(diff.newMode == "100755")
        #expect(diff.similarity == nil)
        #expect(diff.hunks.flatMap(\.lines).map(\.kind) == [.deletion, .addition, .addition])
        #expect(diff.hunks.flatMap(\.lines).map(\.text) == ["README.md", "a", "b"])
    }

    @Test func binarySideMakesTheTypeChangeBinary() throws {
        let diff = try #require(try Fixture.fileDiff(
            ["diff --git a/l b/l", "deleted file mode 100644", "index 1111111..0000000"]
                + ["Binary files a/l and /dev/null differ"]
                + Self.addedSection(mode: "120000", ["@@ -0,0 +1 @@", "+x"])
        ))

        #expect(diff.change == .typeChanged)
        #expect(diff.isBinary)
        #expect(diff.hunks.count == 1)
    }

    @Test func otherSectionPairsFail() {
        let deleteFile = Self.deletedSection(mode: "100644", ["@@ -1 +0,0 @@", "-a"])
        let addFile = Self.addedSection(mode: "100644", ["@@ -0,0 +1 @@", "+a"])
        let addLink = Self.addedSection(mode: "120000", ["@@ -0,0 +1 @@", "+a"])
        let deleteLink = Self.deletedSection(mode: "120000", ["@@ -1 +0,0 @@", "-a"])
        expectParseFailed("add before delete") { _ = try Fixture.parse(addLink + deleteFile) }
        expectParseFailed("same object type (undetected rename)") { _ = try Fixture.parse(deleteFile + addFile) }
        expectParseFailed("delete + delete") { _ = try Fixture.parse(deleteFile + deleteLink) }
        expectParseFailed("third section") { _ = try Fixture.parse(deleteFile + addLink + addFile) }
    }

    @Test func lineLimitCountsBothSections() throws {
        let lines = Self.deletedSection(mode: "100644", ["@@ -1,2 +0,0 @@", "-a", "-b"])
            + Self.addedSection(mode: "120000", ["@@ -0,0 +1 @@", "+x"])

        #expect(try Fixture.parse(lines, maxLines: 2) == .tooLarge)
        #expect(try Fixture.parse(lines, maxLines: 3) != .tooLarge)
    }
}
