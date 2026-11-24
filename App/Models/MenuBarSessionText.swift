import Foundation

/// The menu bar's AI session texts (step 51; a row's own texts, step 52: `MenuBarRowText`), from the `MenuBar` string
/// table. Pure; `bundle` selects the
/// table (a language's `.lproj` in tests), `locale` formats the numbers.
enum MenuBarSessionText {
    static let table = "MenuBar"
    private static let secondsPerMinute = 60
    private static let minutesPerHour = 60

    /// "Working", "Working, 40%", "Needs you", "Idle" or "Error".
    static func state(_ state: MenuBarSessionState, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch state {
        case .working(progress: nil):
            return text("menuBar.state.working", bundle: bundle, locale: locale)
        case let .working(progress?):
            let percent = (Double(progress) / Layout.terminalAgentFullProgress).formatted(.percent.locale(locale))
            return String(
                localized: "menuBar.state.workingProgress", defaultValue: "Working, \(percent)",
                table: table, bundle: bundle, locale: locale
            )
        case .needsYou:
            return text("menuBar.state.needsYou", bundle: bundle, locale: locale)
        case .idle:
            return text("menuBar.state.idle", bundle: bundle, locale: locale)
        case .error:
            return text("menuBar.state.error", bundle: bundle, locale: locale)
        }
    }

    /// "less than a minute", "2 min", "1 h", "1 h 5 min" (whole minutes, rounded down).
    static func duration(_ duration: Duration, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let minutes = Int(duration.components.seconds) / secondsPerMinute
        guard minutes > 0 else {
            return text("menuBar.duration.underMinute", bundle: bundle, locale: locale)
        }
        let hours = minutes / minutesPerHour
        let rest = minutes % minutesPerHour
        if hours == 0 {
            return String(
                localized: "menuBar.duration.minutes", defaultValue: "\(minutes) min",
                table: table, bundle: bundle, locale: locale
            )
        }
        if rest == 0 {
            return String(
                localized: "menuBar.duration.hours", defaultValue: "\(hours) h",
                table: table, bundle: bundle, locale: locale
            )
        }
        return String(
            localized: "menuBar.duration.hoursMinutes", defaultValue: "\(hours) h \(rest) min",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// "Claude Code", "Codex".
    static func agentName(_ agent: TerminalAgentKind, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch agent {
        case .claude: text("menuBar.agent.claude", bundle: bundle, locale: locale)
        case .codex: text("menuBar.agent.codex", bundle: bundle, locale: locale)
        }
    }

    /// The icon's VoiceOver label: "Kite: no AI sessions", "Kite: 2 AI sessions", "Kite: 2 AI sessions, 1 needs you".
    static func iconLabel(
        _ snapshot: MenuBarSessionsSnapshot, appName: String, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let count = snapshot.rows.count
        guard count > 0 else {
            return String(
                localized: "menuBar.icon.none", defaultValue: "\(appName): no AI sessions",
                table: table, bundle: bundle, locale: locale
            )
        }
        let sessions = String(
            localized: "menuBar.icon.sessions", defaultValue: "\(count) AI sessions",
            table: table, bundle: bundle, locale: locale
        )
        let needsYou = snapshot.needsYouCount
        guard needsYou > 0 else {
            return String(
                localized: "menuBar.icon.label", defaultValue: "\(appName): \(sessions)",
                table: table, bundle: bundle, locale: locale
            )
        }
        let attention = String(
            localized: "menuBar.icon.needsYou", defaultValue: "\(needsYou) needs you",
            table: table, bundle: bundle, locale: locale
        )
        return String(
            localized: "menuBar.icon.labelAttention", defaultValue: "\(appName): \(sessions), \(attention)",
            table: table, bundle: bundle, locale: locale
        )
    }

    static func empty(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("menuBar.empty", bundle: bundle, locale: locale)
    }

    static func newSession(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("menuBar.newSession", bundle: bundle, locale: locale)
    }

    /// "Open Kite".
    static func openApp(appName: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "menuBar.openApp", defaultValue: "Open \(appName)",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// Why New AI Session is off: no project window is open.
    static func noProjectHint(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("menuBar.noProject", bundle: bundle, locale: locale)
    }

    static func text(_ key: String.LocalizationValue, bundle: Bundle, locale: Locale) -> String {
        String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
