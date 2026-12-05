import CoreKit
import Foundation
@testable import Kite
import Testing

/// `GitHunkAction.actions` and the hunk discard card's text (HUNKS).
struct GitHunkActionTests {
    private static let hunk = GitDiffHunk(
        oldStart: 12, oldCount: 7, newStart: 12, newCount: 9, heading: "",
        lines: [GitDiffLine(kind: .addition, text: "x", oldLineNumber: nil, newLineNumber: 12)]
    )

    private func file(_ change: GitDiffChange = .modified, binary: Bool = false) -> GitFileDiff {
        GitFileDiff(change: change, isBinary: binary, hunks: binary ? [] : [Self.hunk])
    }

    @Test func eachSideOffersItsActions() {
        #expect(GitHunkAction.actions(side: .unstaged, file: file()) == [.discard, .stage])
        #expect(GitHunkAction.actions(side: .untracked, file: file(.added)) == [.stage])
        #expect(GitHunkAction.actions(side: .staged, file: file()) == [.unstage])
        #expect(GitHunkAction.actions(side: .conflicted, file: file()).isEmpty)
    }

    @Test func intentToAddFileHasNoDiscard() {
        #expect(GitHunkAction.actions(side: .unstaged, file: file(.added)) == [.stage])
    }

    @Test func nothingForBinaryTypeChangeOrNoLines() {
        #expect(GitHunkAction.actions(side: .unstaged, file: file(binary: true)).isEmpty)
        #expect(GitHunkAction.actions(side: .unstaged, file: file(.typeChanged)).isEmpty)
        #expect(GitHunkAction.actions(side: .unstaged, file: nil).isEmpty)
    }

    @Test func titlesInBothLanguages() {
        let english = Locale(identifier: "en")
        let vietnamese = Locale(identifier: "vi")
        #expect(GitHunkAction.stage.title(locale: english) == "Stage Hunk")
        #expect(GitHunkAction.discard.title(locale: english) == "Discard Hunk…")
        #expect(GitHunkAction.unstage.title(locale: vietnamese) == "Bỏ stage đoạn")
    }

    @Test func discardCardNamesTheHunksLines() {
        let request = GitHunkDiscardRequest(
            selection: GitHunkSelection(
                request: GitDiffRequest(path: GitRepositoryPath("a/f.swift"), source: .unstaged),
                file: file(), hunk: Self.hunk
            ),
            fileName: "f.swift"
        )
        #expect(request.lines == 12 ... 20)
        #expect(request.message(locale: Locale(identifier: "en")) == "Lines 12–20 of “f.swift” go back to their "
            + "staged version. Other changes in the file stay. This cannot be undone.")
        #expect(request.action(locale: Locale(identifier: "vi")) == "Bỏ đoạn thay đổi")
    }
}
