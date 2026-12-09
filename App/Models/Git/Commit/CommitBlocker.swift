import Foundation

/// Why the commit button is disabled (UX2-24), in the order `CommitEnablement` checks: no repository status, a
/// conflicted path, an empty summary, nothing to record. `nil` from the initializer means the button works. Pure.
enum CommitBlocker: Sendable, Equatable {
    /// The repository's status is not known (no repository, or it is still loading).
    case noStatus
    /// Conflicted paths must be resolved first.
    case conflicts(Int)
    /// The message has no summary line.
    case emptySummary
    /// No staged change, no amend and no merge to conclude.
    case nothingStaged

    init?(metrics: CommitMessageMetrics, presentation: GitStatusPresentation?, isAmending: Bool) {
        guard let presentation else {
            self = .noStatus
            return
        }
        let conflicts = presentation.rows(in: .conflicted).count
        if conflicts > 0 {
            self = .conflicts(conflicts)
        } else if metrics.isSummaryEmpty {
            self = .emptySummary
        } else if presentation.rows(in: .staged).isEmpty, !isAmending, presentation.operation != .merging {
            self = .nothingStaged
        } else {
            return nil
        }
    }

    /// The reason as the button's tooltip and the line under it; `nil` without a status (there is no commit bar then).
    func reason(bundle: Bundle = .main, locale: Locale = .current) -> String? {
        switch self {
        case .noStatus:
            nil
        case let .conflicts(count):
            String(localized: "git.commit.blocked.conflicts \(count)", table: "Git", bundle: bundle, locale: locale)
        case .emptySummary:
            String(localized: "git.commit.blocked.emptySummary", table: "Git", bundle: bundle, locale: locale)
        case .nothingStaged:
            String(localized: "git.commit.blocked.nothingStaged", table: "Git", bundle: bundle, locale: locale)
        }
    }

    /// The reason also shows as a line under the button: conflicts and nothing staged are not visible in the field;
    /// an empty summary is (the placeholder asks for one), so it is the tooltip only.
    var showsLine: Bool {
        switch self {
        case .conflicts, .nothingStaged: true
        case .noStatus, .emptySummary: false
        }
    }
}
