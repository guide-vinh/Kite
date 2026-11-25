import CoreKit
import Foundation

/// A line above the "This session" or "Against <base>" list saying what it compares and what it may get wrong
/// (FR-GIT-22, FR-GIT-23, G5-C).
enum SessionChangesNotice: Sendable, Equatable, Hashable {
    /// Untracked files left out of the baseline or of now, each with its reason: they are not compared.
    case filesExcluded([GitSnapshotExclusion])
    /// The baseline was taken after the agent started.
    case takenAfterStart
    /// Another AI tab in the same repository has a live baseline: its edits land in the same tree.
    case otherSession(name: String)
    /// "Against <base>" (G5-C): the base branch and the merge base's short id.
    case comparedWithBase(branch: String, shortID: String)

    /// The notice's help: every left-out file with its reason; `nil` for the others.
    func help(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        if case let .filesExcluded(excluded) = self {
            return SessionExclusionText.help(excluded, bundle: bundle, locale: locale)
        }
        return nil
    }

    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case let .filesExcluded(excluded):
            SessionExclusionText.line(excluded, bundle: bundle, locale: locale)
        case .takenAfterStart:
            String(localized: "git.session.notice.afterStart", table: "Git", bundle: bundle, locale: locale)
        case let .otherSession(name):
            String(
                localized: "git.session.notice.otherSession",
                defaultValue: "May include changes from another session (\(name))",
                table: "Git", bundle: bundle, locale: locale
            )
        case let .comparedWithBase(branch, shortID):
            ChangesFilterText.notice(branch: branch, shortID: shortID, bundle: bundle, locale: locale)
        }
    }
}
