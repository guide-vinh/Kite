import CoreKit
import Foundation

/// A menu bar session row's texts (step 52), from the `MenuBar` string table. Pure; `bundle` selects the table (a
/// language's `.lproj` in tests), `locale` formats the numbers. Line 1: name, state chip, time; line 2: the
/// context ("62% · 124k/200k"), the model's short name and the activity ("Waiting: permission", "Running Bash"); the
/// branch is the group header's (`headerSeparator`), or line 2's end in a group without a header. Only
/// tool names and wait reasons, never any text of the session (DECISIONS 2026-11-21, D2).
enum MenuBarRowText {
    private static let secondsPerMinute: Int64 = 60
    private static let minutesPerHour: Int64 = 60

    /// The state chip: "Working", "Needs you", "Idle", "Error" (the percentage is the mark's ring).
    static func chip(_ state: MenuBarSessionState, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch state {
        case .working: text("menuBar.state.working", bundle, locale)
        case .needsYou: text("menuBar.state.needsYou", bundle, locale)
        case .idle: text("menuBar.state.idle", bundle, locale)
        case .error: text("menuBar.state.error", bundle, locale)
        }
    }

    /// Line 1's time, short: "now", "4 min", "2 h" (whole units, rounded down).
    static func time(_ duration: Duration, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let minutes = max(0, duration.components.seconds) / secondsPerMinute
        guard minutes > 0 else {
            return text("menuBar.time.now", bundle, locale)
        }
        guard minutes >= minutesPerHour else {
            return String(
                localized: "menuBar.duration.minutes", defaultValue: "\(minutes) min",
                table: MenuBarSessionText.table, bundle: bundle, locale: locale
            )
        }
        let hours = minutes / minutesPerHour
        return String(
            localized: "menuBar.duration.hours", defaultValue: "\(hours) h",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }

    /// "850", "124k", "1M", "1.2M".
    static func tokens(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        if count >= Limits.menuBarTokensPerMillion {
            let value = (Double(count) / Double(Limits.menuBarTokensPerMillion))
                .formatted(.number.precision(.fractionLength(0 ... 1)).locale(locale))
            return String(
                localized: "menuBar.tokens.millions", defaultValue: "\(value)M",
                table: MenuBarSessionText.table, bundle: bundle, locale: locale
            )
        }
        if count >= Limits.menuBarTokensPerThousand {
            let value = (count / Limits.menuBarTokensPerThousand).formatted(.number.locale(locale))
            return String(
                localized: "menuBar.tokens.thousands", defaultValue: "\(value)k",
                table: MenuBarSessionText.table, bundle: bundle, locale: locale
            )
        }
        return max(0, count).formatted(.number.locale(locale))
    }

    /// "62% · 124k/200k"; "124k tokens" without a window.
    static func context(_ usage: AgentContextUsage, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let used = tokens(usage.usedTokens, bundle: bundle, locale: locale)
        guard let fraction = usage.fraction, let window = usage.windowTokens else {
            return String(
                localized: "menuBar.context.tokens", defaultValue: "\(used) tokens",
                table: MenuBarSessionText.table, bundle: bundle, locale: locale
            )
        }
        let percent = fraction.formatted(.percent.precision(.fractionLength(0)).locale(locale))
        let total = tokens(window, bundle: bundle, locale: locale)
        return String(
            localized: "menuBar.context.window", defaultValue: "\(percent) · \(used)/\(total)",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }

    /// The near-the-window warning beside a row's context (G6, with its glyph): "Context nearly full".
    static func nearWindow(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("menuBar.context.nearWindow", bundle, locale)
    }

    /// The model's short name ("Opus 5.5"), else the agent's name ("Codex").
    static func model(of row: MenuBarSessionRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        row.model.map(MenuBarModelName.short) ?? MenuBarSessionText.agentName(row.agent, bundle: bundle, locale: locale)
    }

    /// "Waiting: permission", "Running Bash"; `nil` when nothing more is known.
    static func activity(of row: MenuBarSessionRow, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        if case let .needsYou(reason?) = row.state {
            return waiting(reason, bundle: bundle, locale: locale)
        }
        guard let tool = row.runningTool, !tool.isEmpty else {
            return nil
        }
        let name = String(tool.prefix(Limits.menuBarToolNameLength))
        return String(
            localized: "menuBar.activity.running", defaultValue: "Running \(name)",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }

    /// Line 2 after the context: "Opus 5.5 · Running Bash".
    static func detail(of row: MenuBarSessionRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let model = model(of: row, bundle: bundle, locale: locale)
        guard let activity = activity(of: row, bundle: bundle, locale: locale) else {
            return model
        }
        return joined(model, activity, bundle: bundle, locale: locale)
    }

    /// Line 2's text after the bar: "62% · 124k/200k · Opus 5.5 · Running Bash"; without context, the detail alone.
    static func secondLine(of row: MenuBarSessionRow, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let detail = detail(of: row, bundle: bundle, locale: locale)
        guard let usage = row.context else {
            return detail
        }
        return joined(context(usage, bundle: bundle, locale: locale), detail, bundle: bundle, locale: locale)
    }

    /// " · ", between a group header's project name and its branch ("harbor · main"; its own spaces are the gaps).
    static func headerSeparator(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("menuBar.header.separator", bundle, locale)
    }

    /// "a · b".
    static func joined(_ first: String, _ second: String, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "menuBar.row.join", defaultValue: "\(first) · \(second)",
            table: MenuBarSessionText.table, bundle: bundle, locale: locale
        )
    }

    static func waiting(_ reason: AgentWaitReason, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch reason {
        case .permission: text("menuBar.waiting.permission", bundle, locale)
        case .input: text("menuBar.waiting.input", bundle, locale)
        case .dialog: text("menuBar.waiting.dialog", bundle, locale)
        case .other: text("menuBar.waiting.other", bundle, locale)
        }
    }

    private static func text(_ key: String.LocalizationValue, _ bundle: Bundle, _ locale: Locale) -> String {
        MenuBarSessionText.text(key, bundle: bundle, locale: locale)
    }
}
