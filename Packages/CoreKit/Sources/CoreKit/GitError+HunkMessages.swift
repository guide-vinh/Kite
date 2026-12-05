import Foundation

extension GitError {
    /// Messages of the hunk cases; reached from `worktreeMessage(bundle:locale:)`.
    func hunkMessage(bundle: Bundle, locale: Locale) -> String {
        switch self {
        case .hunkStale:
            String(localized: "git.error.hunkStale", table: "GitErrors", bundle: bundle, locale: locale)
        case .hunkConflicted:
            String(localized: "git.error.hunkConflicted", table: "GitErrors", bundle: bundle, locale: locale)
        case .hunkUnsupported(.binary):
            String(localized: "git.error.hunkUnsupported.binary", table: "GitErrors", bundle: bundle, locale: locale)
        case .hunkUnsupported(.typeChange), .hunkUnsupported(.submodule):
            String(
                localized: "git.error.hunkUnsupported.typeChange", table: "GitErrors", bundle: bundle, locale: locale
            )
        case .hunkUnsupported(.newFile):
            String(localized: "git.error.hunkUnsupported.newFile", table: "GitErrors", bundle: bundle, locale: locale)
        case .hunkUnsupported(.undecodableText):
            String(
                localized: "git.error.hunkUnsupported.undecodableText",
                table: "GitErrors", bundle: bundle, locale: locale
            )
        default:
            // `.hunkUnsupported(.wrongSide)` is a caller bug (the UI offers each action only on its side); every
            // other case is handled earlier. A generic message rather than a trap.
            String(localized: "git.error.hunkUnsupported", table: "GitErrors", bundle: bundle, locale: locale)
        }
    }
}
