@testable import CoreKit
import Foundation
import Testing

/// The `GitError` cases added for branch, diff, index and commit services (step 29A).
struct GitErrorManagementCaseTests {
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
            error: .wouldOverwrite(files: ["a.txt", "b.txt"]),
            english: "Switching branches would overwrite your local changes. Commit or stash them first.",
            vietnamese: "Chuyển nhánh sẽ ghi đè các thay đổi cục bộ của bạn. Hãy commit hoặc stash chúng trước."
        ),
        Expectation(
            error: .branchNotFound(name: "feature/x"),
            english: "Branch “feature/x” was not found.",
            vietnamese: "Không tìm thấy nhánh “feature/x”."
        ),
        Expectation(
            error: .branchAlreadyExists(name: "main"),
            english: "A branch named “main” already exists.",
            vietnamese: "Đã có nhánh tên “main”."
        ),
        Expectation(
            error: .invalidBranchName(name: "a..b"),
            english: "“a..b” is not a valid branch name.",
            vietnamese: "“a..b” không phải là tên nhánh hợp lệ."
        ),
        Expectation(
            error: .inProgressOperation(.merging),
            english: "A merge or rebase is in progress. Finish or abort it first.",
            vietnamese: "Đang có một merge hoặc rebase dở dang. Hãy hoàn tất hoặc hủy nó trước."
        ),
        Expectation(
            error: .inProgressOperation(.rebasing),
            english: "A merge or rebase is in progress. Finish or abort it first.",
            vietnamese: "Đang có một merge hoặc rebase dở dang. Hãy hoàn tất hoặc hủy nó trước."
        ),
        Expectation(
            error: .noCommits,
            english: "This branch has no commits yet.",
            vietnamese: "Nhánh này chưa có commit nào."
        ),
        Expectation(
            error: .nothingToCommit,
            english: "There are no staged changes to commit.",
            vietnamese: "Không có thay đổi nào đã được stage để commit."
        ),
        Expectation(
            error: .emptyCommitMessage,
            english: "Enter a commit message.",
            vietnamese: "Hãy nhập nội dung commit."
        ),
        Expectation(
            error: .commitFailed(output: "hook said no"),
            english: "The commit failed. See git's output for details.",
            vietnamese: "Commit thất bại. Xem kết quả của git để biết chi tiết."
        ),
        Expectation(
            error: .switchFailed(output: "fatal: locked"),
            english: "The switch failed. See git's output for details.",
            vietnamese: "Chuyển nhánh thất bại. Xem kết quả của git để biết chi tiết."
        ),
        Expectation(
            error: .switchFailedAfterStash,
            english: "Your changes were stashed, but switching branches failed. They are in the stash list.",
            vietnamese: "Các thay đổi đã được stash nhưng chuyển nhánh thất bại. Chúng nằm trong danh sách stash."
        ),
        Expectation(
            error: .unsupportedPath,
            english: "This file name cannot be passed to git because it is not valid UTF-8.",
            vietnamese: "Không thể chuyển tên tệp này cho git vì nó không phải UTF-8 hợp lệ."
        ),
        Expectation(
            error: .snapshotTooLarge(fileCount: 7, totalBytes: 1024),
            english: "There are too many untracked files (7) to record session changes. Add large folders to "
                + ".gitignore and try again.",
            vietnamese: "Có quá nhiều tệp chưa được theo dõi (7) để ghi lại thay đổi của phiên. Hãy thêm các thư "
                + "mục lớn vào .gitignore rồi thử lại."
        ),
        Expectation(
            error: .snapshotStorageFailed,
            english: "Kite could not create a temporary file to record session changes.",
            vietnamese: "Kite không thể tạo tệp tạm để ghi lại thay đổi của phiên."
        ),
    ]

    /// The single-language sub-bundle of `Bundle.module`, independent of the machine's preferred languages.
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

    @Test func switchFailedDescriptionDoesNotContainOutput() throws {
        let error = GitError.switchFailed(output: "secret-switch-output")
        let description = try #require(error.errorDescription)
        #expect(!description.contains("secret-switch-output"))
        #expect(!description.isEmpty)
    }

    @Test func commitFailedDescriptionDoesNotContainOutput() throws {
        let error = GitError.commitFailed(output: "secret-hook-output")
        let description = try #require(error.errorDescription)
        #expect(!description.isEmpty)
        #expect(!description.contains("secret-hook-output"))
        #expect(try !error.localizedMessage(bundle: languageBundle("vi")).contains("secret-hook-output"))
    }

    @Test func wouldOverwriteDescriptionDoesNotListFiles() throws {
        let description = try #require(GitError.wouldOverwrite(files: ["private-name.txt"]).errorDescription)
        #expect(!description.contains("private-name.txt"))
    }

    @Test func repositoryPathDecodes() {
        let valid = GitRepositoryPath("dir/ü file.txt")
        #expect(valid.bytes == Array("dir/ü file.txt".utf8))
        #expect(valid.utf8String == "dir/ü file.txt")
        #expect(valid.displayString == "dir/ü file.txt")
        let invalid = GitRepositoryPath(bytes: [0x61, 0xFF, 0x62])
        #expect(invalid.utf8String == nil)
        #expect(invalid.displayString == "a\u{FFFD}b")
    }

    @Test func fileChangeExposesRepositoryPaths() {
        let change = GitFileChange(
            pathBytes: [0x6E, 0xFF], originalPathBytes: Array("old".utf8),
            indexStatus: .renamed, worktreeStatus: .unmodified, kind: .renamedOrCopied, isSubmodule: false
        )
        #expect(change.repositoryPath == GitRepositoryPath(bytes: [0x6E, 0xFF]))
        #expect(change.originalRepositoryPath == GitRepositoryPath("old"))
        let plain = GitFileChange(
            path: "a", originalPath: nil, indexStatus: .modified, worktreeStatus: .unmodified,
            kind: .ordinary, isSubmodule: false
        )
        #expect(plain.originalRepositoryPath == nil)
    }
}
