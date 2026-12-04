import Foundation

/// Diff sentences built in code (`Git` string table, git spec §11). `bundle` and `locale` select the language in tests.
enum DiffText {
    static func tabAccessibilityLabel(_ label: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.diff.tab.accessibility", defaultValue: "\(label), diff",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// A session diff tab's VoiceOver label (FR-GIT-24).
    static func sessionTabAccessibilityLabel(
        _ label: String, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        String(
            localized: "git.diff.sessionTab.accessibility", defaultValue: "\(label), session diff",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// A size in the units people read for file sizes (`FileSizeText`): `Limits.maxEditableFileSize` reads "2 MB".
    static func size(_ bytes: Int64, locale: Locale = .current) -> String {
        FileSizeText.string(bytes, locale: locale)
    }
}
