import Foundation

/// Why there is no session target (FR-GIT-25): the Review Session Changes item's help while it is disabled.
enum SessionChangesUnavailableReason: Sendable, Equatable {
    case notARepository
    case tooLarge
    case failed
    /// A baseline is still being taken.
    case pending
    case noAISession

    init(_ failure: AISessionBaselineFailure) {
        switch failure {
        case .notARepository: self = .notARepository
        case .tooLarge: self = .tooLarge
        case .failed: self = .failed
        }
    }

    func text(bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .notARepository:
            String(localized: "git.session.unavailable.notARepository", table: "Git", bundle: bundle, locale: locale)
        case .tooLarge:
            String(localized: "git.session.unavailable.tooLarge", table: "Git", bundle: bundle, locale: locale)
        case .failed:
            String(localized: "git.session.unavailable.failed", table: "Git", bundle: bundle, locale: locale)
        case .pending:
            String(localized: "git.session.unavailable.pending", table: "Git", bundle: bundle, locale: locale)
        case .noAISession:
            String(localized: "git.session.unavailable.noAISession", table: "Git", bundle: bundle, locale: locale)
        }
    }
}
