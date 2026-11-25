import Foundation

/// The rail's localized status texts (`ProjectRail` table): the VoiceOver value of a tile (project rail spec §5, e.g.
/// "current project, branch main, 12 uncommitted changes, terminal running, Claude running") and the popover's
/// status lines. `bundle` selects the string table (a language's `.lproj` in tests); `locale` formats the counts.
enum ProjectRailAccessibility {
    private static let table = "ProjectRail"

    /// The tile's accessibility value: only the parts that apply, in spec order, joined by the localized separator.
    static func value(
        for item: ProjectRailItem,
        isCurrent: Bool,
        worktree: ProjectRailEntry.Worktree? = nil,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> String {
        let text = { (key: String.LocalizationValue) in
            String(localized: key, table: table, bundle: bundle, locale: locale)
        }
        var parts: [String] = []
        if isCurrent {
            parts.append(text("projectRail.accessibility.current"))
        }
        if let worktree {
            parts.append(String(
                localized: "projectRail.accessibility.worktree", defaultValue: "worktree of \(worktree.mainName)",
                table: table, bundle: bundle, locale: locale
            ))
        }
        if let branch = item.branch {
            parts.append(String(
                localized: "projectRail.accessibility.branch", defaultValue: "branch \(branch)",
                table: table, bundle: bundle, locale: locale
            ))
        }
        if item.isDirty {
            parts.append(changes(item.changedFileCount, bundle: bundle, locale: locale))
        }
        if item.isTerminalRunning {
            parts.append(text("projectRail.accessibility.terminal"))
        }
        if item.claude == .running {
            let key: String.LocalizationValue = item.agent == .codex
                ? "projectRail.accessibility.codex" : "projectRail.accessibility.claude"
            parts.append(text(key))
        }
        if item.needsAttention {
            parts.append(text("projectRail.accessibility.needsYou"))
        } else if item.hasBellMark {
            parts.append(text("projectRail.accessibility.bell"))
        }
        return parts.joined(separator: text("projectRail.accessibility.separator"))
    }

    /// "12 uncommitted changes" / "1 uncommitted change" (catalog plural variations).
    static func changes(_ count: Int, bundle: Bundle = .main, locale: Locale = .current) -> String {
        String(
            localized: "projectRail.status.changes", defaultValue: "\(count) uncommitted changes",
            table: table, bundle: bundle, locale: locale
        )
    }

    /// The popover's status lines: changes (only in a repository), terminal, and Claude when it runs.
    static func popoverLines(
        for item: ProjectRailItem,
        bundle: Bundle = .main,
        locale: Locale = .current
    ) -> [ProjectRailStatusLine] {
        var lines: [ProjectRailStatusLine] = []
        if item.isDirty {
            lines.append(.init(kind: .changes, text: changes(item.changedFileCount, bundle: bundle, locale: locale)))
        } else if item.branch != nil {
            lines.append(.init(kind: .noChanges, text: String(
                localized: "projectRail.popover.noChanges", table: table, bundle: bundle, locale: locale
            )))
        }
        let terminalKey: String.LocalizationValue = item.isTerminalRunning
            ? "projectRail.popover.terminalRunning" : "projectRail.popover.noTerminal"
        lines.append(.init(
            kind: item.isTerminalRunning ? .terminalRunning : .noTerminal,
            text: String(localized: terminalKey, table: table, bundle: bundle, locale: locale)
        ))
        if item.claude == .running {
            lines.append(.init(kind: .claudeRunning, text: agentRunning(item.agent, bundle: bundle, locale: locale)))
        }
        if item.showsAttentionMark {
            lines.append(.init(kind: .bellRang, text: attention(of: item, bundle: bundle, locale: locale)))
        }
        return lines
    }

    /// "Claude running" / "Codex running" (step 50 A2): the popover line and the row glyph's tooltip.
    static func agentRunning(_ agent: TerminalAgentKind?, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let key: String.LocalizationValue = agent == .codex
            ? "projectRail.popover.codexRunning" : "projectRail.popover.claudeRunning"
        return String(localized: key, table: table, bundle: bundle, locale: locale)
    }

    /// "A terminal needs you" while a tab needs the user (step 50 A3), else "Terminal bell rang".
    static func attention(of item: ProjectRailItem, bundle: Bundle = .main, locale: Locale = .current) -> String {
        let key: String.LocalizationValue = item.needsAttention ? "projectRail.help.needsYou" : "projectRail.help.bell"
        return String(localized: key, table: table, bundle: bundle, locale: locale)
    }
}
