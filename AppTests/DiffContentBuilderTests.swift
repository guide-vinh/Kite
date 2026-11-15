import CoreKit
import EditorKit
import Foundation
@testable import Kite
import Testing

struct DiffContentBuilderTests {
    private func content(
        _ result: GitDiffResult,
        sizes: GitDiffSizes = GitDiffSizes(old: 10, new: 10),
        side: DiffTabSide = .unstaged,
        original: String? = nil
    ) -> DiffContent {
        DiffContentBuilder.content(
            result: result, sizes: sizes, side: side, fileName: "a.swift",
            originalPath: original.map { GitRepositoryPath($0) }
        )
    }

    private static let overLimit = Limits.maxEditableFileSize + 1

    @Test func noChanges() {
        #expect(content(.noChanges).body == .noChanges)
    }

    @Test func linesCarryStats() {
        let result = content(DiffSample.oneLine)
        #expect(result.document != nil)
        #expect(result.stats == DiffStats(added: 1, removed: 1))
    }

    @Test func aSmallPatchOfALargeFileIsLarge() {
        let result = content(DiffSample.oneLine, sizes: GitDiffSizes(old: 1, new: Self.overLimit))
        #expect(result.body == .large(exceedsFileLimit: true))
        #expect(result.notes == [.size(Self.overLimit)])
    }

    @Test func tooLargeDiffOfASmallFileIsNotCalledOverTheLimit() {
        let result = content(.tooLarge, sizes: GitDiffSizes(old: 5, new: 5))
        #expect(result.body == .large(exceedsFileLimit: false))
        #expect(result.notes.isEmpty)
    }

    @Test func tooLargeDiffOfALargeFileIsOverTheLimit() {
        #expect(content(.tooLarge, sizes: GitDiffSizes(old: Self.overLimit, new: nil)).body
            == .large(exceedsFileLimit: true))
    }

    @Test func binaryKeepsBothSizes() {
        let result = content(
            .diff(GitFileDiff(change: .modified, isBinary: true)), sizes: GitDiffSizes(old: 24, new: 26)
        )
        #expect(result.body == .binary(old: 24, new: 26))
        #expect(result.notes == [.binary])
    }

    @Test func renameWithoutChanges() {
        let diff = GitFileDiff(change: .renamed, similarity: 100)
        let result = content(.diff(diff), side: .staged, original: "src/Old.swift")
        #expect(result.body == .renamedOnly)
        #expect(result.notes == [.renamed(similarity: 100)])
        #expect(result.renamedFrom == "src/Old.swift")
    }

    @Test func aLargeRenameWithoutChangesIsStillARename() {
        let diff = GitFileDiff(change: .renamed, similarity: 100)
        #expect(content(.diff(diff), sizes: GitDiffSizes(old: Self.overLimit, new: Self.overLimit))
            .body == .renamedOnly)
    }

    @Test(arguments: [
        ("100644", "100755", DiffModeChange.becameExecutable),
        ("100755", "100644", DiffModeChange.noLongerExecutable),
        ("100644", "120000", DiffModeChange.other),
    ])
    func modeOnly(old: String, new: String, change: DiffModeChange) {
        let result = content(.diff(GitFileDiff(change: .modified, oldMode: old, newMode: new)))
        #expect(result.body == .modeChanged(change))
        #expect(result.notes == [.mode(old: old, new: new)])
    }

    @Test func modePlusContentShowsTheLinesWithTheNote() throws {
        guard case let .diff(diff) = DiffSample.oneLine else {
            throw GitError.parseFailed(detail: "sample")
        }
        var changed = diff
        changed.oldMode = "100644"
        changed.newMode = "100755"
        let result = content(.diff(changed))
        #expect(result.document != nil)
        #expect(result.notes == [.mode(old: "100644", new: "100755")])
    }

    @Test func deletedAndUntrackedNotes() {
        let hunk = DiffSample.hunks(lines: 3)
        #expect(content(.diff(GitFileDiff(change: .deleted, oldMode: "100644", hunks: hunk))).notes == [.deleted])
        #expect(content(.diff(GitFileDiff(change: .added, newMode: "100644", hunks: hunk)), side: .untracked).notes
            == [.untracked])
    }

    @Test func anEmptyNewFileSaysSo() {
        #expect(content(.diff(GitFileDiff(change: .added, newMode: "100644")), side: .untracked).body == .emptyFile)
    }

    @Test func conflictCountsItsRegionAndNotesIt() {
        let result = DiffContentBuilder.conflict(
            text: "a\n<<<<<<< x\nb\n=======\nc\n>>>>>>> y\nd\n", fileName: "a.swift"
        )
        #expect(result.notes == [.conflict])
        #expect(result.stats == DiffStats(added: 5, removed: 0))
        #expect(result.remainingConflicts == 1)
        #expect(result.document?.unified.rows.contains { $0.kind == .added } == false) // UX2-42: own look.
    }

    @Test func aConflictedFileWithoutMarkersSaysSo() {
        let result = DiffContentBuilder.conflict(text: "fixed\n", fileName: "a")
        #expect(result.body == .noConflictMarkers)
        #expect(result.remainingConflicts == 0)
    }

    @Test func theLimitInTheTitleComesFromTheConstant() {
        #expect(DiffText.size(Limits.maxEditableFileSize, locale: Locale(identifier: "en")) == "2 MB")
    }
}
