import CoreKit
import Foundation

/// The texts of Remove Worktree…'s dialogs (G5), from the `Git` string table. Pure; `bundle` selects the language
/// (a `.lproj` in tests). Paths are shown with `~` for the home folder.
enum WorktreeRemovalText {
    private static let table = "Git"

    static func title(_ step: WorktreeRemovalStep, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let name = step.check.worktree.path.lastPathComponent
        return switch step {
        case .refusedMain:
            String(localized: "git.worktree.remove.main.title", table: table, bundle: bundle, locale: locale)
        case .refusedLocked:
            String(localized: "git.worktree.remove.locked.title", table: table, bundle: bundle, locale: locale)
        case .confirm:
            String(
                localized: "git.worktree.remove.confirm.title", defaultValue: "Remove the worktree “\(name)”?",
                table: table, bundle: bundle, locale: locale
            )
        case .refused:
            String(
                localized: "git.worktree.remove.refused.title",
                defaultValue: "“\(name)” has work that would be lost or left behind",
                table: table, bundle: bundle, locale: locale
            )
        case let .confirmLoss(check) where !check.changedFiles.isEmpty:
            String(
                localized: "git.worktree.remove.loss.title", defaultValue: "Delete the changes and remove “\(name)”?",
                table: table, bundle: bundle, locale: locale
            )
        case .confirmLoss:
            String(
                localized: "git.worktree.remove.unmerged.title",
                defaultValue: "Remove “\(name)” with commits that are not merged?",
                table: table, bundle: bundle, locale: locale
            )
        }
    }

    static func message(_ step: WorktreeRemovalStep, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let check = step.check
        let path = display(check.worktree.path)
        switch step {
        case .refusedMain:
            return String(
                localized: "git.worktree.remove.main.message",
                defaultValue: "“\(path)” is the repository’s main worktree. Kite never removes it.",
                table: table, bundle: bundle, locale: locale
            )
        case .refusedLocked:
            return lockedMessage(check, path: path, bundle: bundle, locale: locale)
        case .confirm:
            let folder = deletesFolder(path, bundle: bundle, locale: locale)
            return folder + " " + keepsBranch(check, bundle: bundle, locale: locale)
        case .refused:
            return refusedMessage(check, bundle: bundle, locale: locale)
        case .confirmLoss:
            return lossMessage(check, path: path, bundle: bundle, locale: locale)
        }
    }

    /// The dialog's destructive button: "Remove Worktree", or "Delete Changes and Remove" when files are lost.
    static func destructiveButton(_ step: WorktreeRemovalStep, bundle: Bundle = .main, locale: Locale = .current)
        -> String
    {
        if case .confirmLoss = step, step.losesChanges {
            return String(
                localized: "git.worktree.remove.deleteAndRemove",
                table: table,
                bundle: bundle,
                locale: locale
            )
        }
        return String(localized: "git.worktree.remove.button", table: table, bundle: bundle, locale: locale)
    }

    static func removeAnyway(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.worktree.remove.anyway", table: table, bundle: bundle, locale: locale)
    }

    static func cancel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.worktree.remove.cancel", table: table, bundle: bundle, locale: locale)
    }

    static func okay(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.worktree.remove.ok", table: table, bundle: bundle, locale: locale)
    }

    // MARK: Parts

    private static func lockedMessage(
        _ check: GitWorktreeRemovalCheck, path: String, bundle: Bundle, locale: Locale
    ) -> String {
        if let reason = check.lockReason, !reason.isEmpty {
            return String(
                localized: "git.worktree.remove.locked.reason",
                defaultValue: "“\(path)” is locked: \(reason). Kite does not unlock worktrees.",
                table: table, bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "git.worktree.remove.locked.message",
            defaultValue: "“\(path)” is locked. Kite does not unlock worktrees.",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// Why a plain removal is refused: the changed files, then the unmerged commits (which stay on the branch).
    private static func refusedMessage(_ check: GitWorktreeRemovalCheck, bundle: Bundle, locale: Locale) -> String {
        var parts: [String] = []
        let count = check.changedFiles.count
        if count > 0 {
            parts.append(String(
                localized: "git.worktree.remove.changedFiles",
                defaultValue: "\(count) changed files are not committed.",
                table: table, bundle: bundle, locale: locale
            ))
        }
        if let commits = unmergedSentence(check, bundle: bundle, locale: locale) {
            parts.append(commits)
        }
        return parts.joined(separator: " ")
    }

    /// The second dialog: the files that are deleted (the first few names, then how many more), the folder, and that
    /// the commits stay on the branch.
    private static func lossMessage(
        _ check: GitWorktreeRemovalCheck, path: String, bundle: Bundle, locale: Locale
    ) -> String {
        guard !check.changedFiles.isEmpty else {
            let folder = String(
                localized: "git.worktree.remove.onlyFolder",
                defaultValue: "Nothing is deleted except the folder “\(path)”.",
                table: table, bundle: bundle, locale: locale
            )
            return ([folder] + [unmergedSentence(check, bundle: bundle, locale: locale)].compactMap(\.self))
                .joined(separator: " ")
        }
        let intro = String(
            localized: "git.worktree.remove.lostFiles", table: table, bundle: bundle, locale: locale
        )
        let shown = check.changedFiles.prefix(Limits.worktreeLossFileNames).map(\.displayString)
        var lines = [intro] + shown
        let more = check.changedFiles.count - shown.count
        if more > 0 {
            lines.append(String(
                localized: "git.worktree.remove.andMore", defaultValue: "and \(more) more",
                table: table, bundle: bundle, locale: locale
            ))
        }
        let tail = [deletesFolder(path, bundle: bundle, locale: locale)]
            + [unmergedSentence(check, bundle: bundle, locale: locale)].compactMap(\.self)
        return lines.joined(separator: "\n") + "\n\n" + tail.joined(separator: " ")
    }

    private static func unmergedSentence(_ check: GitWorktreeRemovalCheck, bundle: Bundle, locale: Locale) -> String? {
        guard check.unmergedCommitCount > 0, let base = check.base else {
            return nil
        }
        let count = check.unmergedCommitCount
        let branch = check.worktree.branch ?? ""
        return String(
            localized: "git.worktree.remove.unmergedCommits",
            defaultValue: "\(count) commits are not in “\(base)”; they stay on the branch “\(branch)”.",
            table: table, bundle: bundle, locale: locale
        )
    }

    private static func deletesFolder(_ path: String, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "git.worktree.remove.deletesFolder", defaultValue: "The folder “\(path)” is deleted.",
            table: table, bundle: bundle, locale: locale
        )
    }

    private static func keepsBranch(_ check: GitWorktreeRemovalCheck, bundle: Bundle, locale: Locale) -> String {
        guard let branch = check.worktree.branch else {
            return String(localized: "git.worktree.remove.noBranch", table: table, bundle: bundle, locale: locale)
        }
        return String(
            localized: "git.worktree.remove.keepsBranch", defaultValue: "The branch “\(branch)” is kept.",
            table: table, bundle: bundle, locale: locale
        )
    }

    static func display(_ url: URL) -> String {
        (url.path(percentEncoded: false) as NSString).abbreviatingWithTildeInPath
    }
}
