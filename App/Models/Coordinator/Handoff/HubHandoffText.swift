import Foundation

/// Send to Coordinator…'s texts (G9), from the Terminal string table. Pure; `bundle` selects the table (a language's
/// `.lproj` in tests).
enum HubHandoffText {
    private static let table = "Terminal"

    /// The menu items: "Send to Coordinator…".
    static func menuItem(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.menu", bundle: bundle, locale: locale)
    }

    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.title", bundle: bundle, locale: locale)
    }

    /// What happens on the button, and that Return is not pressed.
    static func explanation(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.explanation", bundle: bundle, locale: locale)
    }

    static func lineLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.lineLabel", bundle: bundle, locale: locale)
    }

    static func noteLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.noteLabel", bundle: bundle, locale: locale)
    }

    static func notePlaceholder(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.notePlaceholder", bundle: bundle, locale: locale)
    }

    static func fileLabel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.fileLabel", bundle: bundle, locale: locale)
    }

    /// While the changed files are read.
    static func loading(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.loading", bundle: bundle, locale: locale)
    }

    static func cancel(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.cancel", bundle: bundle, locale: locale)
    }

    /// The confirm button: "Save and Type Line".
    static func send(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("terminal.handoff.send", bundle: bundle, locale: locale)
    }

    private static func text(_ key: String.LocalizationValue, bundle: Bundle, locale: Locale) -> String {
        String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
