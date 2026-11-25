@testable import CoreKit
import Foundation
import Testing

/// Every `GitBranchNameIssue` has a readable English and Vietnamese message.
struct GitBranchNameIssueMessageTests {
    struct Expectation: Sendable, CustomTestStringConvertible {
        let issue: GitBranchNameIssue
        let english: String
        let vietnamese: String

        var testDescription: String {
            english
        }
    }

    static let expectations: [Expectation] = [
        Expectation(issue: .empty, english: "Enter a branch name.", vietnamese: "Hãy nhập tên nhánh."),
        Expectation(
            issue: .startsWithDash, english: "A branch name cannot start with “-”.",
            vietnamese: "Tên nhánh không được bắt đầu bằng “-”."
        ),
        Expectation(
            issue: .reservedName, english: "“HEAD” and “@” are reserved by git and cannot be branch names.",
            vietnamese: "“HEAD” và “@” là tên git dành riêng, không dùng làm tên nhánh được."
        ),
        Expectation(
            issue: .forbiddenCharacter,
            english: "A branch name cannot contain spaces, control characters or any of these characters: "
                + "“~” “^” “:” “?” “*” “[” “\\”",
            vietnamese: "Tên nhánh không được chứa dấu cách, ký tự điều khiển hay các ký tự sau: "
                + "“~” “^” “:” “?” “*” “[” “\\”"
        ),
        Expectation(
            issue: .doubleDot, english: "A branch name cannot contain “..”.",
            vietnamese: "Tên nhánh không được chứa “..”."
        ),
        Expectation(
            issue: .atBrace, english: "A branch name cannot contain “@{”.",
            vietnamese: "Tên nhánh không được chứa “@{”."
        ),
        Expectation(
            issue: .emptyComponent, english: "A branch name cannot start or end with “/” or contain “//”.",
            vietnamese: "Tên nhánh không được bắt đầu hay kết thúc bằng “/”, hoặc chứa “//”."
        ),
        Expectation(
            issue: .componentStartsWithDot, english: "No part of a branch name between slashes can start with “.”.",
            vietnamese: "Không phần nào giữa các dấu “/” của tên nhánh được bắt đầu bằng “.”."
        ),
        Expectation(
            issue: .componentEndsWithLock,
            english: "No part of a branch name between slashes can end with “.lock”.",
            vietnamese: "Không phần nào giữa các dấu “/” của tên nhánh được kết thúc bằng “.lock”."
        ),
        Expectation(
            issue: .endsWithDot, english: "A branch name cannot end with “.”.",
            vietnamese: "Tên nhánh không được kết thúc bằng “.”."
        ),
        Expectation(
            issue: .branchExists(existing: "Feature"), english: "A branch named “Feature” already exists.",
            vietnamese: "Đã có nhánh tên “Feature”."
        ),
        Expectation(
            issue: .branchPathConflict(existing: "a/b"),
            english: "This name conflicts with the branch “a/b”: one branch name cannot be a folder of another.",
            vietnamese: "Tên này xung đột với nhánh “a/b”: tên một nhánh không được là thư mục của nhánh khác."
        ),
        Expectation(
            issue: .folderExists(name: "ai-session-1"),
            english: "A folder named “ai-session-1” already exists in the worktrees folder.",
            vietnamese: "Thư mục worktree đã có một thư mục tên “ai-session-1”."
        ),
    ]

    private func languageBundle(_ language: String) throws -> Bundle {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        return try #require(Bundle(path: path))
    }

    @Test(arguments: expectations)
    func englishMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.issue.localizedMessage(bundle: languageBundle("en")) == expectation.english)
    }

    @Test(arguments: expectations)
    func vietnameseMessageIsExact(_ expectation: Expectation) throws {
        #expect(try expectation.issue.localizedMessage(bundle: languageBundle("vi")) == expectation.vietnamese)
    }

    @Test func messageUsesTheModuleBundle() {
        #expect(!GitBranchNameIssue.empty.message.isEmpty)
    }
}
