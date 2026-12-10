import Foundation

/// The sessions board's texts (G3), from the `Workspace` string table. Pure; `bundle` selects the table (a language's
/// `.lproj` in tests).
enum SessionsBoardText {
    private static let table = "Workspace"

    /// The board's title: "AI Sessions".
    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "sessionsBoard.title", table: table, bundle: bundle, locale: locale)
    }

    /// A row's Review button: "Review".
    static func review(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "sessionsBoard.review", table: table, bundle: bundle, locale: locale)
    }

    /// The Review button's VoiceOver label: "Review changes of <name>".
    static func reviewAccessibility(of name: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "sessionsBoard.review.accessibility", defaultValue: "Review changes of \(name)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// No agent tab in any open project.
    static func empty(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "sessionsBoard.empty", table: table, bundle: bundle, locale: locale)
    }

    /// The Window menu's Next Session That Needs You item while nothing waits: "No Session Needs You".
    static func noneNeedsYou(bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(localized: "sessionsBoard.noneNeedsYou", table: table, bundle: bundle, locale: locale)
    }

    /// Why the selected row cannot be reviewed: "Can’t review: Not a git repository".
    static func cannotReview(
        _ reason: SessionChangesUnavailableReason, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let text = reason.text(bundle: bundle, locale: locale)
        return String(
            localized: "sessionsBoard.cannotReview", defaultValue: "Can’t review: \(text)",
            table: table, bundle: bundle, locale: locale
        )
    }
}
