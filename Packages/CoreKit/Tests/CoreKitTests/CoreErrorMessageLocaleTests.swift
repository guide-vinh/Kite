@testable import CoreKit
import Foundation
import Testing

/// Every CoreKit error a view shows words itself in the view's language (`message(locale:)`), not the process's: the
/// test process runs in English (`errorDescription` is the English text), and the Vietnamese locale still reads the
/// Vietnamese table (RV-REL3 follow-up).
struct CoreErrorMessageLocaleTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let english = Locale(identifier: "en")
    private static let folder = URL(filePath: "/work/Kite", directoryHint: .isDirectory)

    /// The English message is the process's (`errorDescription`), and the Vietnamese one differs from it.
    private func expectFollowsLocale(_ error: some LocaleMessageError, vietnamese: String? = nil) {
        let english = error.message(locale: Self.english)
        #expect(error.errorDescription == english, "the test process runs in English")
        let text = error.message(locale: Self.vietnamese)
        #expect(text != english)
        #expect(!text.isEmpty)
        if let vietnamese {
            #expect(text == vietnamese)
        }
    }

    @Test func gitErrorFollowsTheGivenLocale() {
        expectFollowsLocale(GitError.notARepository, vietnamese: "Thư mục này không phải là kho git.")
        expectFollowsLocale(GitError.commandFailed(exitCode: 128))
        expectFollowsLocale(GitError.worktreeNotFound)
        expectFollowsLocale(GitError.branchNotFound(name: "main"))
    }

    @Test func gitErrorWrappingAProcessErrorFollowsTheGivenLocale() {
        let process = ProcessError.cancelled(executable: URL(filePath: "/bin/git-like"))
        let error = GitError.processFailed(process)
        expectFollowsLocale(error)
        #expect(error.message(locale: Self.vietnamese) == process.message(locale: Self.vietnamese))
    }

    @Test func processErrorFollowsTheGivenLocale() {
        let tool = URL(filePath: "/bin/tool")
        expectFollowsLocale(
            ProcessError.launchFailed(executable: tool, reason: "denied"),
            vietnamese: "Không thể khởi chạy “tool”: denied"
        )
        expectFollowsLocale(ProcessError.timedOut(executable: tool, timeout: .seconds(5)))
        expectFollowsLocale(ProcessError.cancelled(executable: tool))
    }

    @Test func fileErrorsFollowTheGivenLocale() {
        expectFollowsLocale(
            FileSystemError.permissionDenied(Self.folder), vietnamese: "Bạn không có quyền đọc “/work/Kite/”."
        )
        expectFollowsLocale(FileSystemError.invalidName("a/b"))
        expectFollowsLocale(FileSystemError.trashFailed(Self.folder, code: 4))
        expectFollowsLocale(FileInfoError.unreadable(path: "/work/a.txt"))
        expectFollowsLocale(
            TextFileError.permissionDenied(path: "/work/a.txt"),
            vietnamese: "Bạn không có quyền truy cập “/work/a.txt”."
        )
        expectFollowsLocale(TextFileError.changedOnDisk(path: "/work/a.txt"))
    }

    @Test func projectTaskErrorFollowsTheGivenLocale() {
        expectFollowsLocale(
            ProjectTaskError.tooLarge(path: "package.json"), vietnamese: "“package.json” quá lớn để đọc tìm tác vụ."
        )
        expectFollowsLocale(ProjectTaskError.invalidPackageJSON(path: "package.json"))
    }

    @Test func searchErrorFollowsTheGivenLocale() {
        expectFollowsLocale(SearchError.invalidPattern, vietnamese: "Biểu thức chính quy không hợp lệ.")
        expectFollowsLocale(
            SearchError.git(.notARepository), vietnamese: "Thư mục này không phải là kho git."
        )
        expectFollowsLocale(SearchError.fileSystem(.notFound(Self.folder)))
    }

    @Test func terminalErrorsFollowTheGivenLocale() {
        expectFollowsLocale(
            TerminalError.noUsableShell,
            vietnamese: "Không tìm thấy shell nào dùng được. Hãy kiểm tra login shell của tài khoản người dùng."
        )
        expectFollowsLocale(TerminalError.startFailed(shell: URL(filePath: "/bin/zsh")))
        expectFollowsLocale(TerminalError.pendingInputLimitReached)
        expectFollowsLocale(
            TerminalScrollbackError.cannotWrite(folder: Self.folder),
            vietnamese: "Kite không lưu được nội dung terminal trong “Kite”."
        )
        expectFollowsLocale(TerminalScrollbackError.cannotRead(folder: Self.folder))
    }

    @Test func localNotificationErrorFollowsTheGivenLocale() {
        expectFollowsLocale(LocalNotificationError.authorizationFailed)
        expectFollowsLocale(LocalNotificationError.postFailed)
    }

    @Test func branchNameIssueFollowsTheGivenLocale() {
        #expect(GitBranchNameIssue.empty.message(locale: Self.vietnamese) == "Hãy nhập tên nhánh.")
        #expect(GitBranchNameIssue.empty.message(locale: Self.english) == GitBranchNameIssue.empty.message)
    }

    /// `ErrorMessage.text` words a `LocaleMessageError` in the locale; any other error keeps Foundation's text.
    @Test func errorMessageTextPicksTheLocaleForTypedErrors() {
        #expect(ErrorMessage.text(GitError.notARepository, locale: Self.vietnamese)
            == "Thư mục này không phải là kho git.")
        let system = CocoaError(.fileNoSuchFile)
        #expect(ErrorMessage.text(system, locale: Self.vietnamese) == system.localizedDescription)
    }
}
