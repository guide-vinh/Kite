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
    ]

    @Test(arguments: keys, ["en", "vi"])
    func theKeyResolves(key: String, language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let value = bundle.localizedString(forKey: key, value: nil, table: "Git")
        #expect(value != key)
        #expect(!value.isEmpty)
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
