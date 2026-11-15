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
            parts.append(text("projectRail.accessibility.claude"))
        }
        if item.hasBellMark {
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
            lines.append(.init(kind: .claudeRunning, text: String(
                localized: "projectRail.popover.claudeRunning", table: table, bundle: bundle, locale: locale
            )))
        }
        if item.hasBellMark {
            lines.append(.init(kind: .bellRang, text: String(
                localized: "projectRail.help.bell", table: table, bundle: bundle, locale: locale
            )))
        }
        return lines
    }
}
