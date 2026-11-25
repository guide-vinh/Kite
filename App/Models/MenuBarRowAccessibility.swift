import CoreKit
import Foundation

/// A menu bar session row's VoiceOver label (steps 51, 52): "Claude Code in harbor, fix the login, Needs you, 4 min,
/// context 62%, 124k of 200k tokens[, context near the limit], Opus 5.5, Waiting: permission, branch main". Parts that
/// are unknown are left
/// out. Pure; `bundle` selects the table, `locale` formats the numbers.
enum MenuBarRowAccessibility {
    private static let partSeparator = ", "

    static func label(
        of row: MenuBarSessionRow, now: ContinuousClock.Instant, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let agent = MenuBarSessionText.agentName(row.agent, bundle: bundle, locale: locale)
        let state = MenuBarSessionText.state(row.state, bundle: bundle, locale: locale)
        let project = row.projectName
        let name = row.name
        let lead = String(
            localized: "menuBar.row.accessibility", defaultValue: "\(agent) in \(project), \(name), \(state)",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
        let time = row.since.map { MenuBarSessionText.duration($0.duration(to: now), bundle: bundle, locale: locale) }
        let parts: [String?] = [
            lead,
            time,
            row.context.map { context($0, bundle: bundle, locale: locale) },
            row.isNearWindow ? nearWindow(bundle: bundle, locale: locale) : nil,
            row.model.map(MenuBarModelName.short),
            MenuBarRowText.activity(of: row, bundle: bundle, locale: locale),
            row.branch.map { branch($0, bundle: bundle, locale: locale) },
        ]
        return parts.compactMap(\.self).joined(separator: partSeparator)
    }

    /// "context 62%, 124k of 200k tokens"; "context 124k tokens" without a window.
    static func context(_ usage: AgentContextUsage, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let used = MenuBarRowText.tokens(usage.usedTokens, bundle: bundle, locale: locale)
        guard let fraction = usage.fraction, let window = usage.windowTokens else {
            return String(
                localized: "menuBar.context.accessibilityTokens", defaultValue: "context \(used) tokens",
                table: MenuBarSessionText.table, bundle: bundle, locale: locale
            )
        }
        let percent = fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
        let total = MenuBarRowText.tokens(window, bundle: bundle, locale: locale)
        return String(
            localized: "menuBar.context.accessibility", defaultValue: "context \(percent), \(used) of \(total) tokens",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }

    /// "context near the limit" (G6).
    static func nearWindow(bundle: Bundle = .main, locale: Locale = .current) -> String {
        MenuBarSessionText.text("menuBar.context.accessibilityNearWindow", bundle: bundle, locale: locale)
    }

    private static func branch(_ name: String, bundle: Bundle, locale: Locale) -> String {
        String(
            localized: "menuBar.row.accessibilityBranch", defaultValue: "branch \(name)",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }
}
