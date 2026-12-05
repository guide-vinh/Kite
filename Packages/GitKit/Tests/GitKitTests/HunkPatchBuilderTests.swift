import CoreKit
import Foundation
@testable import GitKit
import Testing

/// `HunkPatchBuilder` and `PatchPathQuoting`: exact patch bytes for each kind of file.
struct HunkPatchBuilderTests {
    private typealias Fixture = DiffFixture

    private static let twoLineHunk = GitDiffHunk(
        oldStart: 10, oldCount: 2, newStart: 14, newCount: 3, heading: "func f()",
        lines: [
            Fixture.context("a", 10, 14), Fixture.deletion("b", 11), Fixture.addition("B", 15),
            Fixture.addition("C", 16),
        ]
    )

    private func selection(
        _ change: GitDiffChange = .modified,
        path: String = "f.txt",
        hunk: GitDiffHunk = twoLineHunk,
        source: GitDiffSource = .unstaged,
        file: GitFileDiff? = nil
    ) -> GitHunkSelection {
        GitHunkSelection(
            request: GitDiffRequest(path: GitRepositoryPath(path), source: source),
            file: file ?? GitFileDiff(change: change, hunks: [hunk]), hunk: hunk
        )
    }

    private func text(_ selection: GitHunkSelection, _ direction: HunkPatchBuilder.Direction) throws -> String {
        try String(decoding: HunkPatchBuilder.patch(selection, direction: direction), as: UTF8.self)
    }

    @Test func modifiedForwardKeepsOldStartAndRecomputesNew() throws {
        #expect(try text(selection(), .forward) == """
        diff --git a/f.txt b/f.txt
        --- a/f.txt
        +++ b/f.txt
        @@ -10,2 +10,3 @@
         a
        -b
        +B
        +C

        """)
    }

    @Test func modifiedReverseKeepsNewStartAndRecomputesOld() throws {
        #expect(try text(selection(source: .staged), .reverse).contains("@@ -14,2 +14,3 @@\n"))
    }

    @Test func emptySideStartIsTheLineBefore() {
        let pureAddition = GitDiffHunk(
            oldStart: 4, oldCount: 0, newStart: 9, newCount: 1, heading: "", lines: [Fixture.addition("x", 9)]
        )
        let pureDeletion = GitDiffHunk(
            oldStart: 4, oldCount: 1, newStart: 9, newCount: 0, heading: "", lines: [Fixture.deletion("x", 4)]
        )
        #expect(String(decoding: HunkPatchBuilder.hunkHeader(pureAddition, direction: .forward), as: UTF8.self)
            == "@@ -4,0 +5,1 @@\n")
        #expect(String(decoding: HunkPatchBuilder.hunkHeader(pureAddition, direction: .reverse), as: UTF8.self)
            == "@@ -8,0 +9,1 @@\n")
        #expect(String(decoding: HunkPatchBuilder.hunkHeader(pureDeletion, direction: .forward), as: UTF8.self)
            == "@@ -4,1 +3,0 @@\n")
        #expect(String(decoding: HunkPatchBuilder.hunkHeader(pureDeletion, direction: .reverse), as: UTF8.self)
            == "@@ -10,1 +9,0 @@\n")
    }

    @Test func addedFileHasNewFileModeAndNoOldSide() throws {
        let hunk = GitDiffHunk(
            oldStart: 0, oldCount: 0, newStart: 1, newCount: 1, heading: "", lines: [Fixture.addition("new", 1)]
        )
        let file = GitFileDiff(change: .added, newMode: "100755", hunks: [hunk])
        #expect(try text(selection(hunk: hunk, source: .untracked, file: file), .forward) == """
        diff --git a/f.txt b/f.txt
        new file mode 100755
        --- /dev/null
        +++ b/f.txt
        @@ -0,0 +1,1 @@
        +new

        """)
    }

    @Test func deletedFileHasDeletedFileModeAndNoNewSide() throws {
        let hunk = GitDiffHunk(
            oldStart: 1, oldCount: 1, newStart: 0, newCount: 0, heading: "", lines: [Fixture.deletion("old", 1)]
        )
        let file = GitFileDiff(change: .deleted, oldMode: "100644", hunks: [hunk])
        #expect(try text(selection(hunk: hunk, source: .staged, file: file), .reverse) == """
        diff --git a/f.txt b/f.txt
        deleted file mode 100644
        --- a/f.txt
        +++ /dev/null
        @@ -1,1 +0,0 @@
        -old

        """)
    }

    @Test func renameIsWrittenAsAChangeOfTheNewPath() throws {
        var renamed = selection(.renamed, path: "new.txt", source: .staged)
        renamed.request.originalPath = GitRepositoryPath("old.txt")
        let patch = try text(renamed, .reverse)
        #expect(patch.hasPrefix("diff --git a/new.txt b/new.txt\n--- a/new.txt\n+++ b/new.txt\n"))
        #expect(!patch.contains("old.txt"))
        #expect(!patch.contains("rename"))
    }

    @Test func modeChangeIsLeftOut() throws {
        let file = GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755", hunks: [Self.twoLineHunk])
        #expect(try !text(selection(file: file), .forward).contains("mode"))
    }

    @Test func carriageReturnAndMissingFinalNewlineComeBack() throws {
        var last = Fixture.addition("end", 2)
        last.isMissingFinalNewline = true
        var crlf = Fixture.context("dos", 1, 1)
        crlf.hasCarriageReturn = true
        let hunk = GitDiffHunk(oldStart: 1, oldCount: 1, newStart: 1, newCount: 2, heading: "", lines: [crlf, last])
        #expect(try text(selection(hunk: hunk), .forward).hasSuffix(
            "@@ -1,1 +1,2 @@\n dos\r\n+end\n\\ No newline at end of file\n"
        ))
    }

    @Test func emptyContextLineKeepsItsPrefix() throws {
        let hunk = GitDiffHunk(
            oldStart: 1, oldCount: 1, newStart: 1, newCount: 2, heading: "",
            lines: [Fixture.context("", 1, 1), Fixture.addition("x", 2)]
        )
        #expect(try text(selection(hunk: hunk), .forward).hasSuffix("@@ -1,1 +1,2 @@\n \n+x\n"))
    }

    @Test(arguments: [
        ("plain/name.txt", "a/plain/name.txt"),
        ("with space.txt", "\"a/with space.txt\""),
        ("tiếng.txt", "\"a/ti\\341\\272\\277ng.txt\""),
        ("line\nbreak\t\"q\"\\.txt", "\"a/line\\nbreak\\t\\\"q\\\"\\\\.txt\""),
        ("del\u{7F}.txt", "\"a/del\\177.txt\""),
    ])
    func pathQuoting(_ path: String, _ expected: String) {
        let name = PatchPathQuoting.name("a/", GitRepositoryPath(path))
        #expect(String(decoding: name, as: UTF8.self) == expected)
    }

    @Test func nonUTF8PathBytesAreOctal() {
        let name = PatchPathQuoting.name("b/", GitRepositoryPath(bytes: [0x66, 0xFF]))
        #expect(String(decoding: name, as: UTF8.self) == "\"b/f\\377\"")
    }

    @Test func binaryAndTypeChangeAreRefused() {
        #expect(throws: GitError.hunkUnsupported(.binary)) {
            try HunkPatchBuilder.patch(
                selection(file: GitFileDiff(change: .modified, isBinary: true)), direction: .forward
            )
        }
        #expect(throws: GitError.hunkUnsupported(.typeChange)) {
            try HunkPatchBuilder.patch(selection(.typeChanged), direction: .forward)
        }
    }

    @Test func lossyTextIsRefused() {
        let hunk = GitDiffHunk(
            oldStart: 1, oldCount: 0, newStart: 1, newCount: 1, heading: "",
            lines: [Fixture.addition("caf\u{FFFD}", 1)]
        )
        #expect(throws: GitError.hunkUnsupported(.undecodableText)) {
            try HunkPatchBuilder.patch(selection(hunk: hunk), direction: .forward)
        }
    }

    /// The patch of every parsed fixture hunk parses back to the same lines (round trip through `GitDiffParser`).
    @Test func patchParsesBackToTheSameHunk() throws {
        var last = Fixture.addition("tail", 16)
        last.isMissingFinalNewline = true
        var hunk = Self.twoLineHunk
        hunk.lines[3] = last
        let data = try HunkPatchBuilder.patch(selection(hunk: hunk), direction: .reverse)
        guard case let .diff(parsed) = try GitDiffParser().parse(data) else {
            Issue.record("patch did not parse as a diff")
            return
        }
        // Reverse keeps the new side's numbers and recomputes the old ones, so compare without line numbers.
        let unnumbered = { (lines: [GitDiffLine]) in
            lines.map { line in
                var copy = line
                copy.oldLineNumber = nil
                copy.newLineNumber = nil
                return copy
            }
        }
        #expect(parsed.hunks.map { unnumbered($0.lines) } == [unnumbered(hunk.lines)])
        #expect(parsed.hunks.first?.newStart == hunk.newStart)
    }
}
