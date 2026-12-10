import Foundation

/// The commit area's sentences with arguments (`Git` string table, git spec §11). `bundle` and `locale` select the
/// language in tests.
enum GitCommitText {
    static func counter(_ length: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.commit.counter", defaultValue: "\(length)/\(Limits.commitSummarySoftLimit)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func amending(_ shortOID: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.commit.amending", defaultValue: "Amending \(shortOID)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// The card's sentence; `ahead` is `nil` without an upstream, and the sentence about it is left out.
    static func amendConfirm(
        shortOID: String,
        subject: String,
        ahead: Int?,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        guard let ahead else {
            return String(
                localized: "git.commit.amend.confirm.messageNoUpstream",
                defaultValue: """
                \(shortOID) “\(subject)” will be replaced by a new commit with the staged changes and this message.
                """,
                table: "Git", bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "git.commit.amend.confirm.message",
            defaultValue: """
            \(shortOID) “\(subject)” will be replaced by a new commit with the staged changes and this message. The \
            branch is \(ahead) commits ahead, so nothing published changes.
            """,
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func success(
        _ shortOID: String,
        subject: String,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        String(
            localized: "git.commit.success", defaultValue: "Committed \(shortOID) · \(subject)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// `success`'s part that never truncates…
    static func successLead(_ shortOID: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.commit.success.lead", defaultValue: "Committed \(shortOID)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// …and the part that gives way to it, with its separator.
    static func successTail(_ subject: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.commit.success.tail", defaultValue: " · \(subject)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func rejectedTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.commit.hook.title", table: "Git", bundle: bundle, locale: locale)
    }

    static func identityHint(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.commit.error.identity", table: "Git", bundle: bundle, locale: locale)
    }

    static func amendStale(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.commit.amend.stale", table: "Git", bundle: bundle, locale: locale)
    }

    static func amendTitle(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.commit.amend.confirm.title", table: "Git", bundle: bundle, locale: locale)
    }

    static func placeholder(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.commit.placeholder", table: "Git", bundle: bundle, locale: locale)
    }
}
