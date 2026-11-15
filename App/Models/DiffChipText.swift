import Foundation

/// The diff header chip's and the Mark resolved question's sentences (`Git` string table). `bundle` and `locale`
/// select the language (the view's `\.locale`, review B-m10; tests).
enum DiffChipText {
    /// The Mark resolved chip's tooltip while conflict regions remain: "3 conflicts remain in this file." (UX2-42;
    /// clicking it asks first, review B-m7).
    static func markResolvedBlocked(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.diff.markResolved.blocked",
            defaultValue: "\(count) conflicts remain in this file.",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// The Mark resolved question's title: "Mark resolved anyway?".
    static func confirmTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.markResolved.confirm.title", defaultValue: "Mark resolved anyway?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// The Mark resolved question's message, with the regions left.
    static func confirmMessage(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.markResolved.confirm.message",
            defaultValue: "\(count) conflict regions are still there. Git will take the content as it is.",
            table: "Git", bundle: bundle, locale: locale
        )
    }
}
