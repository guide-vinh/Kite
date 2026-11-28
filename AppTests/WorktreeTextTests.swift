import CoreKit
import Foundation
@testable import Kite
import Testing

/// G5: the dialog texts name what matters (the folder that is deleted, the branch that is kept, the files that are
/// lost, the commits that stay on the branch), the destructive buttons say what they do, and every text is in English
/// and Vietnamese.
struct WorktreeTextTests {
    private static let english = Locale(identifier: "en")

    @Test func theCleanConfirmationNamesTheFolderAndTheKeptBranch() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let step = WorktreeRemovalStep.confirm(WorktreeFixtures.check())
        #expect(WorktreeRemovalText.title(step, bundle: bundle, locale: Self.english)
            == "Remove the worktree “ai-session-1”?")
        #expect(WorktreeRemovalText.message(step, bundle: bundle, locale: Self.english)
            == "The folder “/work/Kite-worktrees/ai-session-1” is deleted. The branch “ai-session-1” is kept.")
        #expect(WorktreeRemovalText.destructiveButton(step, bundle: bundle, locale: Self.english) == "Remove Worktree")
    }

    @Test func theRefusalSaysWhy() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let step = WorktreeRemovalStep.refused(WorktreeFixtures.check(changed: ["a", "b"], unmerged: 1))
        #expect(WorktreeRemovalText.message(step, bundle: bundle, locale: Self.english)
            == "2 changed files are not committed. 1 commit is not in “main”; it stays on the branch “ai-session-1”.")
        #expect(WorktreeRemovalText.removeAnyway(bundle: bundle, locale: Self.english) == "Remove Anyway…")
    }

    @Test func theSecondDialogNamesTheLostFilesThenHowManyMore() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let names = (1 ... Limits.worktreeLossFileNames + 3).map { "file\($0).txt" }
        let step = WorktreeRemovalStep.confirmLoss(WorktreeFixtures.check(changed: names, unmerged: 2))
        let message = WorktreeRemovalText.message(step, bundle: bundle, locale: Self.english)
        let lines = message.components(separatedBy: "\n")
        #expect(lines.first == "These changes are deleted for good:")
        let limit = Limits.worktreeLossFileNames
        #expect(Array(lines.dropFirst().prefix(limit)) == Array(names.prefix(limit)))
        #expect(message.contains("and 3 more files"))
        #expect(!message.contains(names[limit]), "the rest is only counted")
        #expect(message.contains("2 commits are not in “main”; they stay on the branch “ai-session-1”."))
        #expect(WorktreeRemovalText.destructiveButton(step, bundle: bundle, locale: Self.english)
            == "Delete Changes and Remove")
    }

    @Test func unmergedCommitsWithACleanTreeDeleteOnlyTheFolder() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let step = WorktreeRemovalStep.confirmLoss(WorktreeFixtures.check(unmerged: 1))
        #expect(WorktreeRemovalText.message(step, bundle: bundle, locale: Self.english).hasPrefix(
            "Nothing is deleted except the folder “/work/Kite-worktrees/ai-session-1”."
        ))
        #expect(WorktreeRemovalText.destructiveButton(step, bundle: bundle, locale: Self.english) == "Remove Worktree")
    }

    @Test func aLockedWorktreeNamesItsReason() throws {
        let bundle = try LocalizationBundle.bundle(for: "en")
        let step = WorktreeRemovalStep.refusedLocked(WorktreeFixtures.check(locked: "on a USB disk", isLocked: true))
        #expect(WorktreeRemovalText.message(step, bundle: bundle, locale: Self.english)
            == "“/work/Kite-worktrees/ai-session-1” is locked: on a USB disk. Kite does not unlock worktrees.")
    }

    @Test(arguments: ["en", "vi"])
    func aProjectThatDidNotCloseSaysNothingWasRemoved(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let error = WorktreeRemovalError.projectNotClosed(path: "/work/Kite-worktrees/ai-session-1")
        let message = error.message(bundle: bundle, locale: Locale(identifier: language))
        #expect(message == (language == "en"
                ? "“/work/Kite-worktrees/ai-session-1” could not be closed, so its worktree was not removed. "
                + "Close its window, then try again."
                : "Không đóng được “/work/Kite-worktrees/ai-session-1” nên worktree của nó chưa bị xoá. "
                + "Hãy đóng cửa sổ đó rồi thử lại."))
        let locale = Locale(identifier: language)
        #expect(WorktreeRemovalError.git(.worktreeNotFound).message(bundle: bundle, locale: locale)
            == GitError.worktreeNotFound.message(locale: locale))
    }

    @Test(arguments: ["en", "vi"])
    func everyTextIsLocalized(language: String) throws {
        let bundle = try LocalizationBundle.bundle(for: language)
        let locale = Locale(identifier: language)
        let checks = [
            WorktreeRemovalStep.refusedMain(WorktreeFixtures.check(isMain: true)),
            .refusedLocked(WorktreeFixtures.check(isLocked: true)),
            .confirm(WorktreeFixtures.check()),
            .refused(WorktreeFixtures.check(changed: ["a"], unmerged: 1)),
            .confirmLoss(WorktreeFixtures.check(changed: ["a"], unmerged: 1)),
            .confirmLoss(WorktreeFixtures.check(unmerged: 1)),
        ]
        var texts = checks.flatMap { step in
            [
                WorktreeRemovalText.title(step, bundle: bundle, locale: locale),
                WorktreeRemovalText.message(step, bundle: bundle, locale: locale),
                WorktreeRemovalText.destructiveButton(step, bundle: bundle, locale: locale),
            ]
        }
        texts += [
            WorktreeSheetText.title(bundle: bundle, locale: locale),
            WorktreeSheetText.fieldLabel(bundle: bundle, locale: locale),
            WorktreeSheetText.folderLabel(bundle: bundle, locale: locale),
            WorktreeSheetText.origin(.branch("main"), bundle: bundle, locale: locale),
            WorktreeSheetText.origin(.detached(shortID: "1a2b3c4"), bundle: bundle, locale: locale),
            WorktreeSheetText.create(bundle: bundle, locale: locale),
            WorktreeSheetText.cancel(bundle: bundle, locale: locale),
            WorktreeSheetText.creating(bundle: bundle, locale: locale),
            WorktreeRemovalText.removeAnyway(bundle: bundle, locale: locale),
            WorktreeRemovalText.cancel(bundle: bundle, locale: locale),
        ]
        let reasons: [WorktreeUnavailableReason] = [
            .noProject, .reading, .notRepository, .submodule, .cannotOpenTab, .mainWorktree, .notWorktree, .busy,
        ]
        texts += reasons.map { $0.text(bundle: bundle, locale: locale) }
        for text in texts {
            #expect(!text.isEmpty)
            #expect(!text.contains("git.worktree") && !text.contains("terminal.worktree"), "\(language): \(text)")
            #expect(!text.contains("%@") && !text.contains("%lld"), "\(language): \(text)")
        }
        let menu = bundle.localizedString(forKey: "terminal.menu.newAISessionInWorktree", value: nil, table: "Terminal")
        #expect(menu == (language == "en" ? "New AI Session in New Worktree…" : "Phiên AI mới trong worktree mới…"))
        let remove = bundle.localizedString(forKey: "git.menu.removeWorktree", value: nil, table: "Git")
        #expect(remove == (language == "en" ? "Remove Worktree…" : "Xoá worktree…"))
        let rail = bundle.localizedString(forKey: "projectRail.menu.removeWorktree", value: nil, table: "ProjectRail")
        #expect(rail == remove)
    }
}
