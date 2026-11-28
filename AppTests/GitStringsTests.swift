import Foundation
@testable import Kite
import Testing

/// Every key of the `Git` table this round uses resolves in English and in Vietnamese (a missing one comes back as its
/// key). The strings with arguments are checked by value in their own suites.
struct GitStringsTests {
    static let keys = [
        "git.menu.title", "git.branch.open", "git.branch.open.hint", "git.branch.placeholder",
        "git.branch.section.local", "git.branch.section.matching", "git.branch.sortedBy", "git.branch.current",
        "git.branch.error.invalid", "git.branch.error.slash", "git.branch.retry",
        "git.branch.switchBlocked.operation", "git.branch.switchBlocked.rebase", "git.branch.footer.switch",
        "git.branch.footer.create", "git.branch.footer.branches", "git.switch.cancel", "git.switch.progress.clean",
        "git.switch.refused.hint", "git.switch.stash.action", "git.switch.stash.confirm.action",
        "git.relative.yesterday", "git.relative.lastWeek",
        "git.changes.stageAll", "git.changes.unstageAll", "git.changes.stage", "git.changes.unstage",
        "git.changes.discard", "git.changes.markResolved", "git.changes.nothingStaged", "git.menu.stageAll",
        "git.menu.unstageAll", "git.menu.discard", "git.discard.message.many", "git.discard.message.mixed",
        "git.discard.action", "git.discard.untracked.message.many", "git.discard.untracked.action",
        "git.menu.commit", "git.commit.placeholder", "git.commit.hint", "git.commit.action", "git.commit.committing",
        "git.commit.amend", "git.commit.amend.confirm.title", "git.commit.amend.pushed", "git.commit.amend.stale",
        "git.commit.hook.title", "git.commit.hook.edit", "git.commit.hook.copy", "git.commit.hook.dismiss",
        "git.commit.error.identity", "git.diff.empty.message",
    ]

    @Test(arguments: keys, ["en", "vi"])
    func theKeyResolves(key: String, language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let value = bundle.localizedString(forKey: key, value: nil, table: "Git")
        #expect(value != key)
        #expect(!value.isEmpty)
    }

    @Test func thereIsNoCommitUndo() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        #expect(bundle.localizedString(forKey: "git.commit.undo", value: nil, table: "Git") == "git.commit.undo")
    }

    @Test func theCommitSentencesAreInBothLanguages() throws {
        let vi = try LocalizationBundle.bundle(for: "vi")
        let en = try LocalizationBundle.bundle(for: "en")
        #expect(GitCommitText.counter(29, bundle: vi) == "29/50")
        #expect(GitCommitText.amending("a1b", bundle: vi) == "Đang sửa a1b")
        #expect(GitCommitText.success("a1b", subject: "s", bundle: vi) == "Đã commit a1b · s")
        #expect(GitCommitText.successLead("a1b", bundle: vi) == "Đã commit a1b")
        #expect(GitCommitText.successTail("s", bundle: vi) == " · s")
        #expect(GitCommitText.rejectedTitle(bundle: en) == "The commit was rejected")
        #expect(GitCommitText.rejectedTitle(bundle: vi) == "Commit đã bị từ chối")
        #expect(GitCommitText.amendConfirm(shortOID: "a", subject: "s", ahead: nil, bundle: vi) == """
        a “s” sẽ được thay bằng commit mới với phần đã stage và thông điệp này.
        """)
        let many = GitCommitText.amendConfirm(shortOID: "a", subject: "s", ahead: 3, bundle: en)
        #expect(many.hasSuffix("The branch is 3 commits ahead, so nothing published changes."))
        let one = GitCommitText.amendConfirm(shortOID: "a", subject: "s", ahead: 1, bundle: en)
        #expect(one.hasSuffix("The branch is 1 commit ahead, so nothing published changes."))
        let vietnamese = GitCommitText.amendConfirm(shortOID: "a", subject: "s", ahead: 3, bundle: vi)
        #expect(vietnamese.hasSuffix("Nhánh đang đi trước 3 commit nên không ảnh hưởng tới commit nào đã đẩy."))
        let stale = GitCommitText.amendStale(bundle: vi)
        #expect(stale == "Commit cuối đã thay đổi. Hãy bật lại “Sửa commit cuối” để xem lại.")
    }

    @Test func theSentencesWithArgumentsAreTranslated() throws {
        let vi = try LocalizationBundle.bundle(for: "vi")
        #expect(BranchPopupText.createTitle("x", bundle: vi) == "Tạo nhánh “x”")
        #expect(BranchPopupText.createSource("main", bundle: vi) == "từ main · ⌘↩ để tạo và chuyển")
        #expect(BranchPopupText.emptyTitle("q", bundle: vi) == "Không có nhánh khớp “q”")
        #expect(BranchPopupText.emptyMessage("main", bundle: vi) == "Nhấn ↩ để tạo từ main.")
        #expect(BranchPopupText.progressTitle("main", bundle: vi) == "Đang chuyển sang main…")
        #expect(BranchPopupText.refusedTitle("main", bundle: vi) == "Không thể chuyển sang main")
        #expect(BranchPopupText.stashKept(bundle: vi) == "Thay đổi của bạn đã được stash thành stash@{0}.")
        #expect(BranchPopupText.limit(412, bundle: vi) == "Nhập để lọc 412 nhánh")
    }
}
