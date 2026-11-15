import Foundation

/// The diff header chip's sentences (`Git` string table). `bundle` and `locale` select the language in tests.
enum DiffChipText {
    /// The disabled Mark resolved chip's tooltip: "3 conflicts remain in this file. Resolve them first." (UX2-42).
    static func markResolvedBlocked(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.diff.markResolved.blocked",
            defaultValue: "\(count) conflicts remain in this file. Resolve them first.",
            table: "Git", bundle: bundle, locale: locale
        )
    }
}
