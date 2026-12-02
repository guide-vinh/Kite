import Foundation

/// The coordinator's introduction's texts (HUBINTRO), from the ProjectRail string table. Pure; `bundle` selects the
/// table (a language's `.lproj` in tests and renders).
enum CoordinatorIntroText {
    private static let table = "ProjectRail"

    /// "Coordinator" / "Agent tổng".
    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.title", bundle: bundle, locale: locale)
    }

    /// What the coordinator is.
    static func what(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.what", bundle: bundle, locale: locale)
    }

    /// How it is used, and that the projects stay usable directly.
    static func how(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.how", bundle: bundle, locale: locale)
    }

    /// What Start does, concretely.
    static func startExplanation(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.startExplanation", bundle: bundle, locale: locale)
    }

    static func folderLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.folderLabel", bundle: bundle, locale: locale)
    }

    /// In place of the path when no hub folder can be named (no Documents folder).
    static func noFolder(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.noFolder", bundle: bundle, locale: locale)
    }

    static func change(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.change", bundle: bundle, locale: locale)
    }

    static func changeHelp(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.change.help", bundle: bundle, locale: locale)
    }

    static func cancel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.cancel", bundle: bundle, locale: locale)
    }

    static func start(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("coordinator.intro.start", bundle: bundle, locale: locale)
    }

    private static func text(_ key: String.LocalizationValue, bundle: Bundle, locale: Locale) -> String {
        String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
