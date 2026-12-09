import Foundation

/// The terminal strip overflow buttons' tooltips and VoiceOver labels (brief 42 Peer 6 fix round 1, brief 43 Peer 5
/// item 9), plural-correct through the String Catalog: "2 more tabs" for the pills hidden on the right
/// (`terminal.overflow.label`, as since step 42), "2 more tabs on the left", and for one button that lists both sides
/// "2 more tabs on the left and 3 more tabs on the right" (joined with the language's list words, `ListFormatter`).
enum TerminalTabOverflowLabel {
    private static let table = "Terminal"

    /// "<n> more tab(s)". `bundle` selects the string table (a language's `.lproj` in tests).
    static func text(hiddenCount: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "terminal.overflow.label", defaultValue: "\(hiddenCount) more tabs",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// The label of `button`, by the side(s) its pills are hidden on.
    static func text(
        for button: TerminalTabOverflowButton,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        switch button.direction {
        case .trailing:
            return text(hiddenCount: button.trailing.count, bundle: bundle, locale: locale)
        case .leading:
            return leading(button.leading.count, bundle: bundle, locale: locale)
        case .both:
            let formatter = ListFormatter()
            formatter.locale = locale
            let parts = [
                leading(button.leading.count, bundle: bundle, locale: locale),
                trailingSide(button.trailing.count, bundle: bundle, locale: locale),
            ]
            return formatter.string(from: parts) ?? parts.joined(separator: " ")
        }
    }

    /// "<n> more tab(s) on the left".
    private static func leading(_ count: Int, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "terminal.overflow.label.leading", defaultValue: "\(count) more tabs on the left",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// "<n> more tab(s) on the right" (the second half of the both-sides label).
    private static func trailingSide(_ count: Int, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "terminal.overflow.label.trailingSide", defaultValue: "\(count) more tabs on the right",
            table: table, bundle: bundle, locale: locale
        )
    }
}
