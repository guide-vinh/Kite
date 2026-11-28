import CoreKit
import Foundation
@testable import Kite
import Testing

/// The discard state machine, the rows that may be discarded, and what the card says, in English and in Vietnamese.
struct GitDiscardFlowTests {
    private typealias Factory = GitStatusFactory

    private func row(
        _ path: String,
        in section: GitSectionKind = .unstaged,
        isSubmodule: Bool = false
    ) -> GitChangeRow {
        GitChangeRow(change: Factory.change(path, worktree: .modified, isSubmodule: isSubmodule), section: section)
    }

    private func request(_ rows: GitChangeRow...) throws -> GitDiscardRequest {
        try #require(GitDiscardRequest(rows: rows))
    }

    @Test func oneTrackedFileLoadsCountsBeforeTheCard() throws {
        var flow = GitDiscardFlow()
        let tracked = row("a.txt")
        #expect(try flow.apply(.request(request(tracked))) == .loadCounts(tracked))
        #expect(flow.apply(.confirm) == nil, "no card yet: nothing to confirm")
        flow.apply(.countsLoaded(GitDiscardCounts(added: 2, removed: 1)))
        guard case let .confirming(request) = flow.phase else {
            Issue.record("the card must be up")
            return
        }
        #expect(request.counts == GitDiscardCounts(added: 2, removed: 1))
    }

    @Test func onlyConfirmRunsAndOnlyOnce() throws {
        var flow = GitDiscardFlow()
        let untracked = row("u.txt", in: .untracked)
        #expect(try flow.apply(.request(request(untracked))) == nil, "no counts for an untracked file")
        let command = flow.apply(.confirm)
        #expect(command == .run(.discard(tracked: [], untracked: [GitRepositoryPath("u.txt")])))
        #expect(flow.phase == .idle)
        #expect(flow.apply(.confirm) == nil)
    }

    @Test func cancelLeavesNothingToConfirm() throws {
        var flow = GitDiscardFlow()
        try flow.apply(.request(request(row("u.txt", in: .untracked))))
        flow.apply(.cancel)
        #expect(flow.phase == .idle)
        #expect(flow.apply(.confirm) == nil)
    }

    @Test func aSecondRequestWaitsForTheFirst() throws {
        var flow = GitDiscardFlow()
        let first = try request(row("u.txt", in: .untracked))
        flow.apply(.request(first))
        try flow.apply(.request(request(row("v.txt", in: .untracked))))
        #expect(flow.phase == .confirming(first))
    }

    @Test func rowsWithoutDiscardAreLeftOut() {
        let staged = row("s.txt", in: .staged)
        let conflicted = row("c.txt", in: .conflicted)
        let submodule = row("sub", isSubmodule: true)
        #expect(GitDiscardRequest(rows: [staged, conflicted, submodule]) == nil)
        let mixed = GitDiscardRequest(rows: [staged, row("a.txt")])
        #expect(mixed?.rows.map(\.path) == ["a.txt"])
    }

    @Test func rowActionsFollowTheBrief() {
        #expect(row("a").actions == [.discard, .stage])
        #expect(row("a", in: .untracked).actions == [.discard, .stage])
        #expect(row("a", in: .staged).actions == [.unstage], "requirement 8: no Discard on a staged row")
        #expect(row("a", in: .conflicted).actions == [.markResolved])
        #expect(row("a", isSubmodule: true).actions == [.stage])
    }

    @Test func countsComeFromTheDiffOrNotAtAll() {
        let lines = [
            GitDiffLine(kind: .addition, text: "a", oldLineNumber: nil, newLineNumber: 1),
            GitDiffLine(kind: .addition, text: "b", oldLineNumber: nil, newLineNumber: 2),
            GitDiffLine(kind: .deletion, text: "c", oldLineNumber: 1, newLineNumber: nil),
            GitDiffLine(kind: .context, text: "d", oldLineNumber: 2, newLineNumber: 3),
        ]
        let hunk = GitDiffHunk(oldStart: 1, oldCount: 2, newStart: 1, newCount: 3, heading: "", lines: lines)
        let text = GitFileDiff(change: .modified, hunks: [hunk])
        #expect(GitDiscardCounts(result: .diff(text)) == GitDiscardCounts(added: 2, removed: 1))
        #expect(GitDiscardCounts(result: .diff(GitFileDiff(change: .modified, isBinary: true))) == nil)
        #expect(GitDiscardCounts(result: .diff(GitFileDiff(change: .modified, oldMode: "100644", newMode: "100755"))) ==
            nil)
        #expect(GitDiscardCounts(result: .tooLarge) == nil)
        #expect(GitDiscardCounts(result: .noChanges) == nil)
    }

    @Test func theCardStatesExactlyWhatIsLost() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        var counted = try request(row("Packages/Kit/Word.swift"))
        counted.counts = GitDiscardCounts(added: 24, removed: 2)
        let card = GitDiscardCard(request: counted, bundle: english)
        #expect(card.title == "Discard changes to Word.swift?")
        #expect(card.message == """
        24 added and 2 removed lines in Packages/Kit/Word.swift will be lost. Staged changes to this file are kept. \
        This cannot be undone.
        """)
        #expect(card.action == "Discard")
        #expect(card.files.isEmpty)
        let fallback = try GitDiscardCard(request: request(row("a.bin")), bundle: english)
        #expect(fallback.message == """
        Changes to a.bin will be lost. Staged changes to this file are kept. This cannot be undone.
        """)
    }

    @Test func anUntrackedFileGoesToTheTrash() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let card = try GitDiscardCard(request: request(row("docs/notes.txt", in: .untracked)), bundle: english)
        #expect(card.title == "Move notes.txt to the Trash?")
        #expect(card
            .message ==
            "docs/notes.txt is not tracked by git. It will be moved to the Trash, where you can restore it.")
        #expect(card.action == "Move to Trash")
    }

    @Test func aSelectionListsItsFilesAndAMixedOneStatesBothOutcomes() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let many = try GitDiscardCard(request: request(row("a"), row("b"), row("c")), bundle: english)
        #expect(many.title == "Discard changes to 3 files?")
        #expect(many.files.map(\.path) == ["a", "b", "c"])
        let mixed = try GitDiscardCard(request: request(row("a"), row("u", in: .untracked)), bundle: english)
        #expect(mixed.title == "Discard changes to 2 files?")
        #expect(mixed.message.contains("Tracked files lose their changes"))
        #expect(mixed.message.contains("Untracked files are moved to the Trash"))
        #expect(mixed.action == "Discard")
        let trash = try GitDiscardCard(
            request: request(row("u", in: .untracked), row("v", in: .untracked)), bundle: english
        )
        #expect(trash.title == "Move 2 files to the Trash?")
        #expect(trash.action == "Move to Trash")
    }

    @Test func aLongListSaysHowManyMoreItHolds() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vi = try LocalizationBundle.bundle(for: "vi")
        func rows(_ count: Int) -> [GitChangeRow] {
            (0 ..< count).map { row("f\($0)") }
        }
        let shown = Limits.switchConflictRows
        func card(_ count: Int, _ bundle: Bundle) throws -> GitDiscardCard {
            try GitDiscardCard(request: #require(GitDiscardRequest(rows: rows(count))), bundle: bundle)
        }
        #expect(try card(shown, english).moreFiles == nil, "all of them show")
        #expect(try card(shown + 1, english).moreFiles == "and 1 more file")
        #expect(try card(shown + 35, english).moreFiles == "and 35 more files")
        #expect(try card(shown + 35, english).files.count == shown + 35, "the strip still holds them all")
        #expect(try card(shown + 2, vi).moreFiles == "và 2 tệp nữa")
    }

    @Test func theCardIsVietnameseToo() throws {
        let vi = try LocalizationBundle.bundle(for: "vi")
        var counted = try request(row("a.txt"))
        counted.counts = GitDiscardCounts(added: 1, removed: 2)
        #expect(GitDiscardCard(request: counted, bundle: vi).message == """
        1 dòng thêm và 2 dòng xoá trong a.txt sẽ bị mất. Những phần đã stage vẫn được giữ nguyên. Không thể hoàn tác.
        """)
        let single = try GitDiscardCard(request: request(row("a.txt")), bundle: vi)
        #expect(single.title == "Bỏ các thay đổi trong a.txt?")
        #expect(single.action == "Bỏ thay đổi")
        #expect(single.message == """
        Các thay đổi trong a.txt sẽ bị mất. Những phần đã stage vẫn được giữ nguyên. Không thể hoàn tác.
        """)
        let many = try GitDiscardCard(request: request(row("a"), row("b")), bundle: vi)
        #expect(many.message == """
        Các thay đổi trong những tệp này sẽ bị mất. Những phần đã stage vẫn được giữ nguyên. Không thể hoàn tác.
        """)
        let mixed = try GitDiscardCard(request: request(row("a"), row("u", in: .untracked)), bundle: vi)
        #expect(mixed.title == "Bỏ các thay đổi trong 2 tệp?")
        #expect(mixed.message == """
        Các tệp đã theo dõi sẽ mất thay đổi và không thể hoàn tác; những phần đã stage vẫn được giữ nguyên. \
        Các tệp chưa theo dõi được chuyển vào Thùng rác, nơi bạn có thể khôi phục lại.
        """)
        #expect(GitChangesText.trashSkipped(1, bundle: vi).hasPrefix("1 tệp không được chuyển"))
    }

    @Test func aPluralSkipNoticeReadsRight() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        #expect(GitChangesText.trashSkipped(1, bundle: english).hasPrefix("1 file was not moved"))
        #expect(GitChangesText.trashSkipped(2, bundle: english).hasPrefix("2 files were not moved"))
    }

    @Test func theCardIsCentredAndStaysInsideTheWindow() {
        let wide = GitDiscardCardGeometry(
            window: CGSize(width: 1440, height: 900), preferredWidth: 440, top: 120, edgeMargin: 8
        ).placement
        #expect(wide.origin == CGPoint(x: 500, y: 120))
        #expect(wide.width == 440)
        let narrow = GitDiscardCardGeometry(
            window: CGSize(width: 400, height: 600), preferredWidth: 440, top: 120, edgeMargin: 8
        ).placement
        #expect(narrow.width == 384)
        #expect(narrow.origin.x == 8)
    }
}
