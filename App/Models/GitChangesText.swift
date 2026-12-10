import Foundation

/// The Changes panel's sentences with arguments (`Git` string table, git spec §11). `bundle` and `locale` select the
/// language in tests.
enum GitChangesText {
    static func discardTitle(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.title", defaultValue: "Discard changes to \(name)?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func discardTitleMany(_ files: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.title.many", defaultValue: "Discard changes to \(files) files?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// Under the card's file list: `files` more than it shows.
    static func discardMore(_ files: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.more", defaultValue: "and \(files) more files",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func discardMessage(
        _ counts: GitDiscardCounts,
        path: String,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        String(
            localized: "git.discard.message",
            defaultValue: """
            \(counts.added) added and \(counts.removed) removed lines in \(path) will be lost. Staged changes to this \
            file are kept. This cannot be undone.
            """,
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func discardMessageNoCounts(_ path: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.message.noCounts",
            defaultValue: "Changes to \(path) will be lost. Staged changes to this file are kept. This cannot be undone.",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func trashTitle(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.untracked.title", defaultValue: "Move \(name) to the Trash?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func trashTitleMany(_ files: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.untracked.title.many", defaultValue: "Move \(files) files to the Trash?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func trashMessage(_ path: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.untracked.message",
            defaultValue: "\(path) is not tracked by git. It will be moved to the Trash, where you can restore it.",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// The banner after the strict gate: `files` were no longer untracked just before the move.
    static func trashSkipped(_ files: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.discard.skipped",
            defaultValue: "\(files) files were not moved to the Trash because they are no longer untracked.",
            table: "Git", bundle: bundle, locale: locale
        )
    }
}
