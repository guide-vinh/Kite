import CoreKit
import Foundation
@testable import Kite
import Testing

/// The App's errors, banners and failure cards word an error in the view's language (`message(locale:)`), not the
/// process's: the test process runs in English (`errorDescription` is the English text), and the Vietnamese locale
/// still reads the Vietnamese tables (RV-REL3 follow-up).
@MainActor
struct AppErrorMessageLocaleTests {
    private static let vietnamese = Locale(identifier: "vi")
    private static let english = Locale(identifier: "en")

    /// The English message is the process's (`errorDescription`); the Vietnamese one differs and is not a key.
    private func expectFollowsLocale(
        _ error: some LocaleMessageError, sourceLocation: SourceLocation = #_sourceLocation
    ) {
        let english = error.message(locale: Self.english)
        #expect(error.errorDescription == english, "the test process runs in English", sourceLocation: sourceLocation)
        let vietnamese = error.message(locale: Self.vietnamese)
        #expect(vietnamese != english, sourceLocation: sourceLocation)
        #expect(!vietnamese.isEmpty && !vietnamese.contains("error."), sourceLocation: sourceLocation)
    }

    @Test func settingsErrorsFollowTheGivenLocale() {
        expectFollowsLocale(SettingsError.unreadable(key: "terminal.fontSize"))
        expectFollowsLocale(SettingsError.notSaved(key: "terminal.fontSize"))
        let center = SettingsErrorCenter()
        center.report(.notSaved(key: "k"))
        #expect(center.message(locale: Self.vietnamese)
            == SettingsError.notSaved(key: "k").message(locale: Self.vietnamese))
        #expect(center.message(locale: Self.vietnamese) != center.message)
    }

    @Test func projectAndFileOpenErrorsFollowTheGivenLocale() {
        expectFollowsLocale(ProjectOpenError.notFound(path: "/work/Kite"))
        expectFollowsLocale(ProjectOpenError.notADirectory(path: "/work/a.txt"))
        expectFollowsLocale(ProjectOpenError.file(.needsProject(path: "/a.txt")))
        expectFollowsLocale(ProjectOpenError.hubTemplate(.noDefaultFolder))
        expectFollowsLocale(ProjectOpenError.worktree(.git(.worktreeNotFound)))
        expectFollowsLocale(FileOpenError.notFound(path: "/work/a.txt"))
        expectFollowsLocale(FileOpenError.unreadable(path: "/work/a.txt"))
        expectFollowsLocale(FileActionError.openFailed(path: "/work/a.txt"))
        expectFollowsLocale(FileActionError.putBackRefused(name: "a.txt"))
    }

    @Test func coordinatorErrorsFollowTheGivenLocale() {
        expectFollowsLocale(CoordinatorHubNotice.storedFolderMissing(path: "/work/Hub", hub: "/work/Kite Hub"))
        expectFollowsLocale(CoordinatorHubNotice.storedFolderIsProject(path: "/work/App", hub: "/work/Kite Hub"))
        expectFollowsLocale(HubTemplateError.resourceMissing(name: "CLAUDE.md"))
        expectFollowsLocale(HubTemplateError.writeFailed(path: "/work/Kite Hub/CLAUDE.md"))
        expectFollowsLocale(HubHandoffError.hubNotReady(path: "/work/Kite Hub"))
        expectFollowsLocale(HubHandoffError.writeFailed(path: "/work/Kite Hub/a.md", reason: "Disk full."))
        expectFollowsLocale(HubHandoffError.notTyped(path: "/work/Kite Hub/a.md"))
    }

    @Test func gitFailuresFollowTheGivenLocale() {
        expectFollowsLocale(WorktreeRemovalError.git(.worktreeLocked(reason: nil)))
        expectFollowsLocale(WorktreeRemovalError.projectNotClosed(path: "/work/Kite-worktrees/a"))
        expectFollowsLocale(GitChangesFailure.trashSkipped(files: 2))
        for step in BranchGitStep.allCases {
            expectFollowsLocale(GitStepFailure(error: .commandFailed(exitCode: 1), step: step))
        }
        expectFollowsLocale(GitStepFailure(error: .branchNotFound(name: "main"), step: .switching))
    }

    @Test func cardAndPaneTextsFollowTheGivenLocale() throws {
        let texts: [CommitFailureText] = [.rejected, .amendStale, .identityHint, .error(.nothingToCommit)]
        for text in texts {
            #expect(text.text(locale: Self.vietnamese) != text.text(locale: Self.english), "\(text)")
        }
        let diff = DiffLoadFailure.git(.notARepository)
        #expect(diff.message(locale: Self.vietnamese) == GitError.notARepository.message(locale: Self.vietnamese))
        #expect(diff.message(locale: Self.vietnamese) != GitError.notARepository.errorDescription)
        let file = DiffLoadFailure.file(.unreadable(path: "/work/a.txt"))
        #expect(file.message(locale: Self.vietnamese) != file.message(locale: Self.english))
        let reason = WorktreeUnavailableReason.failed(.gitNotFound)
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        #expect(reason.text(bundle: vietnamese, locale: Self.vietnamese)
            == GitError.gitNotFound.message(locale: Self.vietnamese))
    }

    /// The window's banner keeps the typed error and words it in the banner's language.
    @Test func workspaceBannerFollowsTheGivenLocale() {
        let errors = WorkspaceErrorReporter()
        errors.report(GitError.notARepository)
        #expect(errors.message == GitError.notARepository.errorDescription)
        #expect(errors.message(locale: Self.vietnamese) == "Thư mục này không phải là kho git.")
        errors.report(CocoaError(.fileNoSuchFile))
        #expect(errors.message(locale: Self.vietnamese) == CocoaError(.fileNoSuchFile).localizedDescription)
        errors.dismiss()
        #expect(errors.message(locale: Self.vietnamese) == nil)
    }
}
