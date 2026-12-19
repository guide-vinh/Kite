import CoreKit
import Foundation

/// The texts of the trust sheet (`RepositoryTrustSheet`), from the `Git` string table. Pure; `bundle` selects the
/// language (a `.lproj` in tests). Paths under `home` are shown with `~`.
enum RepositoryTrustText {
    private static let table = "Git"
    static let keyValueSeparator = " = "

    static func title(_ action: RepositoryTrustAction, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch action {
        case .commit: String(localized: "git.trust.title.commit", table: table, bundle: bundle, locale: locale)
        case .stage: String(localized: "git.trust.title.stage", table: table, bundle: bundle, locale: locale)
        case .unstage: String(localized: "git.trust.title.unstage", table: table, bundle: bundle, locale: locale)
        case .discard: String(localized: "git.trust.title.discard", table: table, bundle: bundle, locale: locale)
        case .switchBranch:
            String(localized: "git.trust.title.switchBranch", table: table, bundle: bundle, locale: locale)
        case .stashAndSwitch:
            String(localized: "git.trust.title.stashAndSwitch", table: table, bundle: bundle, locale: locale)
        case .createBranch:
            String(localized: "git.trust.title.createBranch", table: table, bundle: bundle, locale: locale)
        case .addWorktree:
            String(localized: "git.trust.title.addWorktree", table: table, bundle: bundle, locale: locale)
        case .removeWorktree:
            String(localized: "git.trust.title.removeWorktree", table: table, bundle: bundle, locale: locale)
        }
    }

    static func message(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.trust.message", table: table, bundle: bundle, locale: locale)
    }

    /// What each button does, under the list.
    static func note(offersRunWithoutHooks: Bool, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let remember = String(localized: "git.trust.remember", table: table, bundle: bundle, locale: locale)
        guard offersRunWithoutHooks else { return remember }
        return remember + " " + String(localized: "git.trust.hooksOnly", table: table, bundle: bundle, locale: locale)
    }

    /// One listed item: "Hook: pre-commit", or the config key and its value (`~` for the home folder).
    static func item(_ item: RepositoryCodeItem, home: URL, bundle: Bundle = .main, locale: Locale = .current)
        -> String
    {
        switch item.kind {
        case .hook:
            let name = item.name
            return String(
                localized: "git.trust.item.hook", defaultValue: "Hook: \(name)", table: table, bundle: bundle,
                locale: locale
            )
        case .hooksPath, .command:
            return item.name + keyValueSeparator + abbreviatingHome(in: item.value ?? "", home: home)
        }
    }

    /// After the listed items: how many more there are.
    static func more(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "git.trust.more", defaultValue: "and \(count) more", table: table, bundle: bundle, locale: locale
        )
    }

    static func trust(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.trust.trust", table: table, bundle: bundle, locale: locale)
    }

    static func runWithoutHooks(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.trust.withoutHooks", table: table, bundle: bundle, locale: locale)
    }

    static func cancel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "git.trust.cancel", table: table, bundle: bundle, locale: locale)
    }

    /// Every `<home>/` in `text` (a path or a command line) as `~/`; `<home>` alone as `~`.
    static func abbreviatingHome(in text: String, home: URL) -> String {
        let homePath = (home.path(percentEncoded: false) as NSString).standardizingPath
        guard !homePath.isEmpty, homePath != "/" else { return text }
        if text == homePath {
            return "~"
        }
        return text.replacingOccurrences(of: homePath + "/", with: "~/")
    }
}
