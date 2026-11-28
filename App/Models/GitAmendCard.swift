import Foundation

/// What the amend confirmation says (git spec §6, G04), kept typed so the card words it in its `\.locale`'s language.
struct GitAmendCard: Sendable, Equatable {
    let shortOID: String
    let subject: String
    /// How many commits the branch is ahead of its upstream; `nil` without an upstream.
    let ahead: Int?

    func title(locale: Locale) -> String {
        GitCommitText.amendTitle(bundle: LocalizedBundle.bundle(for: locale), locale: locale)
    }

    func message(locale: Locale) -> String {
        GitCommitText.amendConfirm(
            shortOID: shortOID, subject: subject, ahead: ahead,
            bundle: LocalizedBundle.bundle(for: locale), locale: locale
        )
    }
}
