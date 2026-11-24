import CoreKit
import Foundation

/// The branch popup's and the switch cards' sentences (`Git` string table, git spec §11). `bundle` and `locale` select
/// the language in tests.
enum BranchPopupText {
    /// "Type to filter 412 branches".
    static func limit(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.branch.limit", defaultValue: "Type to filter \(count) branches",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// The note under a list cut at its limit: "Type to filter 412 branches" before a filter is typed, "Showing 50 of
    /// 214 matches" once one is (UX2-28: the first read as if the typed filter did nothing).
    static func limitNote(
        query: String, shown: Int, matches: Int, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        guard !query.isEmpty else {
            return limit(matches, bundle: bundle, locale: locale)
        }
        return String(
            localized: "git.branch.limit.filtered", defaultValue: "Showing \(shown) of \(matches) matches",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func createTitle(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.branch.create", defaultValue: "Create branch “\(name)”",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func createSource(_ source: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.branch.create.from", defaultValue: "from \(source) · ⌘↩ to create and switch",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func emptyTitle(_ query: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.branch.empty.title", defaultValue: "No branch matches “\(query)”",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func emptyMessage(_ source: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.branch.empty.message", defaultValue: "Press ↩ to create it from \(source).",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func progressTitle(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.switch.progress.title", defaultValue: "Switching to \(name)…",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// "Carrying 5 uncommitted changes. Terminals keep running.", or the second sentence alone without changes.
    static func progressMessage(_ changes: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        guard changes > 0 else {
            return String(localized: "git.switch.progress.clean", table: "Git", bundle: bundle, locale: locale)
        }
        return String(
            localized: "git.switch.progress.message",
            defaultValue: "Carrying \(changes) uncommitted changes. Terminals keep running.",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func refusedTitle(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.switch.refused.title", defaultValue: "Can’t switch to \(name)",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func refusedMessage(_ files: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.switch.refused.message",
            defaultValue: "Your local changes to \(files) files would be overwritten by checkout.",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func stashTitle(_ changes: Int, name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.switch.stash.confirm.title",
            defaultValue: "Stash \(changes) changes and switch to \(name)?",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    static func stashMessage(_ name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.switch.stash.confirm.message",
            defaultValue: """
            The changes are kept in a stash named “kite: switch to \(name)”. Nothing is discarded; apply it later from \
            the terminal with git stash pop.
            """,
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// "Your changes are stashed as stash@{0}."
    static func stashKept(bundle: Bundle = .main, locale: Locale = .current) -> String {
        let entry = stashEntry
        return String(
            localized: "git.switch.stash.kept", defaultValue: "Your changes are stashed as \(entry).",
            table: "Git", bundle: bundle, locale: locale
        )
    }

    /// What the popup's error row and a switch card say about `error`. `.commandFailed` holds only an exit code, which
    /// tells a user nothing, so it becomes a sentence about `step`; every other error keeps its own description.
    static func failure(
        _ error: GitError,
        during step: BranchGitStep,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        guard case .commandFailed = error else {
            return error.errorDescription ?? error.localizedDescription
        }
        return switch step {
        case .listing: String(localized: "git.failure.list", table: "Git", bundle: bundle, locale: locale)
        case .creating: String(localized: "git.failure.create", table: "Git", bundle: bundle, locale: locale)
        case .switching: String(localized: "git.failure.switch", table: "Git", bundle: bundle, locale: locale)
        case .stashing: String(localized: "git.failure.stash", table: "Git", bundle: bundle, locale: locale)
        case .staging: String(localized: "git.failure.stage", table: "Git", bundle: bundle, locale: locale)
        case .unstaging: String(localized: "git.failure.unstage", table: "Git", bundle: bundle, locale: locale)
        case .discarding: String(localized: "git.failure.discard", table: "Git", bundle: bundle, locale: locale)
        }
    }

    /// Git's name for the newest stash, where a failed "Stash and switch" leaves the changes.
    static let stashEntry = "stash@{0}"
}
