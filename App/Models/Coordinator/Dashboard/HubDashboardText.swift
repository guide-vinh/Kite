import Foundation

/// The Coordinator dashboard's texts (HUBV2), from the `HubDashboard` string table. Pure; `bundle` selects the table
/// (the view's language, `LocalizedBundle`), `locale` formats the numbers.
enum HubDashboardText {
    static let table = "HubDashboard"
    private static let separator = " · "
    private static let statusFileName = "STATUS.md"
    /// Under a minute the footer says "just now" (the age's smallest unit is a minute).
    private static let secondsPerMinute: TimeInterval = 60

    static func title(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.title", bundle, locale)
    }

    static func decisionsSection(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.section.decisions", bundle, locale)
    }

    static func supervisorsSection(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.section.supervisors", bundle, locale)
    }

    static func otherSection(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.section.other", bundle, locale)
    }

    /// "1 working · 2 need you · 1 blocked": the states that have a row, in `HubSupervisorState.Kind` order.
    static func summary(_ snapshot: HubDashboardSnapshot, bundle: Bundle = .main, locale: Locale = .current) -> String {
        HubSupervisorState.Kind.allCases.compactMap { kind -> String? in
            let count = snapshot.count(kind)
            return count == 0 ? nil : summaryPart(kind, count: count, bundle: bundle, locale: locale)
        }
        .joined(separator: separator)
    }

    static func state(_ state: HubSupervisorState, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch state.kind {
        case .working: text("hubDashboard.state.working", bundle, locale)
        case .needsYou: text("hubDashboard.state.needsYou", bundle, locale)
        case .blocked: text("hubDashboard.state.blocked", bundle, locale)
        case .notOpen: text("hubDashboard.state.notOpen", bundle, locale)
        case .idle: text("hubDashboard.state.idle", bundle, locale)
        }
    }

    static func action(_ action: HubDashboardAction, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch action {
        case .answer: text("hubDashboard.action.answer", bundle, locale)
        case .jump: text("hubDashboard.action.jump", bundle, locale)
        case .start: text("hubDashboard.action.start", bundle, locale)
        case .open: text("hubDashboard.action.open", bundle, locale)
        case .send: text("hubDashboard.action.send", bundle, locale)
        }
    }

    /// The age of a report: "now", "3 min", "2 h" (the sessions board's units); `nil` when unknown.
    static func age(since date: Date?, now: Date, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        date.map { MenuBarRowText.time(.seconds(max(0, now.timeIntervalSince($0))), bundle: bundle, locale: locale) }
    }

    /// The footer: "ledger.md · STATUS.md · read 2 min ago", "… · reading…".
    static func footer(
        readAt: Date?, now: Date, isReading: Bool, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let freshness: String
        if isReading || readAt == nil {
            freshness = text("hubDashboard.footer.reading", bundle, locale)
        } else if let readAt, now.timeIntervalSince(readAt) >= secondsPerMinute {
            let age = MenuBarRowText.time(.seconds(now.timeIntervalSince(readAt)), bundle: bundle, locale: locale)
            freshness = String(
                localized: "hubDashboard.footer.ago", defaultValue: "read \(age) ago",
                table: table, bundle: bundle, locale: locale
            )
        } else {
            freshness = text("hubDashboard.footer.justNow", bundle, locale)
        }
        let files = [FileManagerHubDashboardReader.ledgerFileName, statusFileName]
        return (files + [freshness]).joined(separator: separator)
    }

    /// Why a file was not read, one line: "STATUS.md is missing", "No path in projects.md".
    static func problem(
        _ problem: HubFileProblem, file: String = statusFileName, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        switch problem {
        case .missing:
            String(
                localized: "hubDashboard.problem.missing",
                defaultValue: "\(file) is missing",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .tooLarge:
            String(
                localized: "hubDashboard.problem.tooLarge",
                defaultValue: "\(file) is too large to read",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .unreadable:
            String(
                localized: "hubDashboard.problem.unreadable",
                defaultValue: "\(file) could not be read",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .noPath: text("hubDashboard.problem.noPath", bundle, locale)
        case .folderMissing: text("hubDashboard.problem.folderMissing", bundle, locale)
        }
    }

    static func directNote(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.row.direct", bundle, locale)
    }

    static func empty(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.empty", bundle, locale)
    }

    static func notWatching(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.footer.notWatching", bundle, locale)
    }

    static func refresh(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.refresh", bundle, locale)
    }

    static func hide(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.hide", bundle, locale)
    }

    /// The narrow window's strip: "Show the dashboard over the terminal".
    static func showOver(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.showOver", bundle, locale)
    }

    static func resize(bundle: Bundle = .main, locale: Locale = .current) -> String {
        text("hubDashboard.resize", bundle, locale)
    }

    /// The draft Answer in Coordinator types (no Return): one line naming the project and the decision.
    static func answerDraft(
        project: String, decision: String, bundle: Bundle = .main, locale: Locale = .current
    ) -> String {
        let question = decision.split(whereSeparator: \.isNewline).joined(separator: " ")
        return String(
            localized: "hubDashboard.answerDraft", defaultValue: "About \(project)'s decision “\(question)”: ",
            table: table, bundle: bundle, locale: locale
        )
    }

    private static func summaryPart(
        _ kind: HubSupervisorState.Kind, count: Int, bundle: Bundle, locale: Locale
    ) -> String {
        switch kind {
        case .working:
            String(
                localized: "hubDashboard.summary.working",
                defaultValue: "\(count) working",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .needsYou:
            String(
                localized: "hubDashboard.summary.needsYou",
                defaultValue: "\(count) need you",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .blocked:
            String(
                localized: "hubDashboard.summary.blocked",
                defaultValue: "\(count) blocked",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .notOpen:
            String(
                localized: "hubDashboard.summary.notOpen",
                defaultValue: "\(count) not open",
                table: table,
                bundle: bundle,
                locale: locale
            )
        case .idle:
            String(
                localized: "hubDashboard.summary.idle",
                defaultValue: "\(count) idle",
                table: table,
                bundle: bundle,
                locale: locale
            )
        }
    }

    private static func text(_ key: String.LocalizationValue, _ bundle: Bundle, _ locale: Locale) -> String {
        String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
