import Foundation

/// The commit success toast's text, kept typed so the toast words it in its `\.locale`'s language.
/// `CommitSuccessFit` says how it gives way.
struct CommitSuccess: Sendable, Equatable {
    let id = UUID()
    let shortOID: String
    /// The message's summary line.
    let subject: String

    /// The whole sentence, for the tooltip and accessibility.
    func text(locale: Locale) -> String {
        GitCommitText.success(shortOID, subject: subject, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    /// "Committed a9f3c1e": never truncated.
    func lead(locale: Locale) -> String {
        GitCommitText.successLead(shortOID, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    /// " · subject": what truncates, or drops whole.
    func tail(locale: Locale) -> String {
        GitCommitText.successTail(subject, bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }
}
