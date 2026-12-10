import CoreKit
import Foundation

/// The notice for the untracked files a session snapshot left out (FR-GIT-22), pure: one short line with the count and
/// the reasons ("3 files not included: 2 too large, 1 nested repository"), and the full list for its help.
enum SessionExclusionText {
    /// The reasons in the order the line names them.
    enum Kind: CaseIterable {
        case tooLarge, nestedRepository, notARegularFile, vanished, unreadable

        init(_ reason: GitSnapshotExclusionReason) {
            switch reason {
            case .tooLarge: self = .tooLarge
            case .nestedRepository: self = .nestedRepository
            case .notARegularFile: self = .notARegularFile
            case .vanished: self = .vanished
            case .unreadable: self = .unreadable
            }
        }
    }

    static func line(_ excluded: [GitSnapshotExclusion], bundle: Bundle = .main, locale: Locale = .current) -> String {
        let kinds = excluded.map { Kind($0.reason) }
        let parts = Kind.allCases.compactMap { kind -> String? in
            let count = kinds.count { $0 == kind }
            return count > 0 ? countText(kind, count, bundle: bundle, locale: locale) : nil
        }
        let reasons = parts.joined(separator: ", ")
        return String(
            localized: "git.session.notice.excluded",
            defaultValue: "\(excluded.count) files not included: \(reasons)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// One line per file: "path: reason".
    static func help(_ excluded: [GitSnapshotExclusion], bundle: Bundle = .main, locale: Locale = .current) -> String {
        excluded.map { exclusion in
            let path = exclusion.path.displayString
            let reason = reasonText(Kind(exclusion.reason), bundle: bundle, locale: locale)
            return String(
                localized: "git.session.exclusion.line", defaultValue: "\(path): \(reason)",
                table: "Git", bundle: bundle, locale: locale
            )
        }
        .joined(separator: "\n")
    }

    private static func countText(_ kind: Kind, _ count: Int, bundle: Bundle, locale: Locale) -> String {
        switch kind {
        case .tooLarge:
            String(
                localized: "git.session.exclusion.count.tooLarge", defaultValue: "\(count) too large",
                table: "Git", bundle: bundle, locale: locale
            )
        case .nestedRepository:
            String(
                localized: "git.session.exclusion.count.nestedRepository",
                defaultValue: "\(count) nested repositories", table: "Git", bundle: bundle, locale: locale
            )
        case .notARegularFile:
            String(
                localized: "git.session.exclusion.count.notARegularFile",
                defaultValue: "\(count) not regular files", table: "Git", bundle: bundle, locale: locale
            )
        case .vanished:
            String(
                localized: "git.session.exclusion.count.vanished", defaultValue: "\(count) removed meanwhile",
                table: "Git", bundle: bundle, locale: locale
            )
        case .unreadable:
            String(
                localized: "git.session.exclusion.count.unreadable", defaultValue: "\(count) unreadable",
                table: "Git", bundle: bundle, locale: locale
            )
        }
    }

    private static func reasonText(_ kind: Kind, bundle: Bundle, locale: Locale) -> String {
        switch kind {
        case .tooLarge:
            String(localized: "git.session.exclusion.reason.tooLarge", table: "Git", bundle: bundle, locale: locale)
        case .nestedRepository:
            String(
                localized: "git.session.exclusion.reason.nestedRepository", table: "Git", bundle: bundle, locale: locale
            )
        case .notARegularFile:
            String(
                localized: "git.session.exclusion.reason.notARegularFile", table: "Git", bundle: bundle, locale: locale
            )
        case .vanished:
            String(localized: "git.session.exclusion.reason.vanished", table: "Git", bundle: bundle, locale: locale)
        case .unreadable:
            String(localized: "git.session.exclusion.reason.unreadable", table: "Git", bundle: bundle, locale: locale)
        }
    }
}
