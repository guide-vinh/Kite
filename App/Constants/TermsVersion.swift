/// The version of Kite's Terms & Conditions (TERMS.md, the Terms string table). Bump `current` whenever the text
/// changes in substance: every user whose accepted version (`AppSettings.acceptedTermsVersion`) is lower is asked once
/// more at the next launch.
enum TermsVersion {
    /// The terms this build ships.
    static let current = 1

    /// Whether a user who accepted `accepted` must accept `current` before using the app. Pure.
    static func needsAcceptance(accepted: Int, current: Int = current) -> Bool {
        accepted < current
    }
}
