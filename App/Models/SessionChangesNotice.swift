import Foundation

/// A line above the "This session" list saying what it may get wrong (FR-GIT-22, FR-GIT-23).
enum SessionChangesNotice: Sendable, Equatable, Hashable {
    /// Untracked files over the per-file limit, in the baseline or in now, are not compared.
    case largeFilesSkipped(Int)
    /// The baseline was taken after the agent started.
    case takenAfterStart
    /// Another AI tab in the same repository has a live baseline: its edits land in the same tree.
    case otherSession(name: String)

    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .largeFilesSkipped(count):
            String(
                localized: "git.session.notice.largeFiles", defaultValue: "Large files not included: \(count)",
                table: "Git", bundle: bundle, locale: locale
            )
        case .takenAfterStart:
            String(localized: "git.session.notice.afterStart", table: "Git", bundle: bundle, locale: locale)
        case let .otherSession(name):
            String(
                localized: "git.session.notice.otherSession",
                defaultValue: "May include changes from another session (\(name))",
                table: "Git", bundle: bundle, locale: locale
            )
        }
    }
}
