@testable import CoreKit
import Foundation
import Testing

/// The `GitError` cases of the worktree service (G5-A), in English and Vietnamese.
struct GitErrorWorktreeCaseTests {
    struct Expectation: Sendable, CustomTestStringConvertible {
        let error: GitError
        let english: String
        let vietnamese: String

        var testDescription: String {
            english
        }
    }

    static let expectations: [Expectation] = [
        Expectation(
            error: .worktreeInSubmodule,
            english: "Worktrees cannot be added to a submodule. Open the main project instead.",
            vietnamese: "Không thể thêm worktree cho một submodule. Hãy mở dự án chính."
        ),
        Expectation(
            error: .worktreePathExists(path: "/p/app-worktrees/x"),
            english: "The folder “/p/app-worktrees/x” already exists. Choose another branch name.",
            vietnamese: "Thư mục “/p/app-worktrees/x” đã tồn tại. Hãy chọn tên nhánh khác."
        ),
        Expectation(
            error: .worktreeNotFound,
            english: "This folder is not a worktree of the repository.",
            vietnamese: "Thư mục này không phải là worktree của repository."
        ),
        Expectation(
            error: .worktreeLocked(reason: nil),
            english: "This worktree is locked. Unlock it with git first.",
            vietnamese: "Worktree này đang bị khóa. Hãy mở khóa bằng git trước."
        ),
        Expectation(
            error: .worktreeLocked(reason: "on a USB disk"),
            english: "This worktree is locked (“on a USB disk”). Unlock it with git first.",
            vietnamese: "Worktree này đang bị khóa (“on a USB disk”). Hãy mở khóa bằng git trước."
        ),
        Expectation(
            error: .worktreeNotRemovable(changedFileCount: 2, unmergedCommitCount: 1),
            english: "This worktree has uncommitted files or commits that are not in its base branch, so it was not "
                + "removed.",
            vietnamese: "Worktree này có tệp chưa commit hoặc commit chưa có trong nhánh gốc nên chưa được xóa."
        ),
        Expectation(
            error: .cannotRemoveMainWorktree,
            english: "The main worktree cannot be removed.",
            vietnamese: "Không thể xóa worktree chính."
        ),
        Expectation(
            error: .worktreeFolderCreationFailed,
            english: "Kite could not create the folder for the new worktree.",
            vietnamese: "Kite không thể tạo thư mục cho worktree mới."
        ),
        Expectation(
            error: .worktreeAddFailed(output: "fatal: hook"),
            english: "Creating the worktree failed. See git's output for details.",
            vietnamese: "Tạo worktree thất bại. Xem kết quả của git để biết chi tiết."
        ),
        Expectation(
            error: .worktreeRemoveFailed(output: "fatal: busy"),
            english: "Removing the worktree failed. See git's output for details.",
            vietnamese: "Xóa worktree thất bại. Xem kết quả của git để biết chi tiết."
        ),
        Expectation(
            error: .worktreeBaseNotRecorded,
            english: "The worktree was created, but Kite could not record its base branch. The main branch is used "
                + "instead.",
            vietnamese: "Đã tạo worktree nhưng Kite không thể ghi lại nhánh gốc của nó. Nhánh chính sẽ được dùng thay "
                + "thế."
        ),
    ]

    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test(arguments: expectations)
    func englishMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.error.localizedMessage(bundle: languageBundle("en")) == expectation.english)
    }

    @Test(arguments: expectations)
    func vietnameseMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.error.localizedMessage(bundle: languageBundle("vi")) == expectation.vietnamese)
    }

    @Test func failureOutputIsNotInTheDescription() throws {
        for error in [GitError.worktreeAddFailed(output: "secret-add"), .worktreeRemoveFailed(output: "secret-add")] {
            let description = try #require(error.errorDescription)
            #expect(!description.contains("secret-add"))
            #expect(try !error.localizedMessage(bundle: languageBundle("vi")).contains("secret-add"))
        }
    }
}
