import Foundation

/// The copy's English texts the menu bar checks rely on (L2.ai.*), from the app's string catalogs (each names its
/// table and key) and source. The copy runs English (`LaunchArguments`).
public enum L2MenuBarLabels {
    /// `MenuBar.xcstrings` `menuBar.empty`: the panel without sessions.
    public static let empty = "No AI sessions running"
    /// `MenuBar.xcstrings` `menuBar.state.*`.
    public static let working = "Working"
    public static let needsYou = "Needs you"
    public static let idle = "Idle"
    public static let error = "Error"
    /// `MenuBar.xcstrings` `menuBar.time.now`, `menuBar.duration.underMinute`, `.minutes`, `.hours`, `.hoursMinutes`.
    public static let now = "now"
    public static let underMinute = "less than a minute"
    /// `MenuBar.xcstrings` `menuBar.row.accessibility` "%1$@ in %2$@, %3$@, %4$@": the joiner of agent and project.
    public static let rowAgentJoiner = " in "
    /// The same joiner in Vietnamese (`menuBar.row.accessibility`: "%1$@ trong %2$@, …").
    public static let rowAgentJoinerVietnamese = " trong "
    /// `MenuBar.xcstrings` `menuBar.row.accessibilityBranch` "branch %@".
    public static let branchPrefix = "branch "
    /// `MenuBar.xcstrings` `menuBar.newSession` and `menuBar.openApp` "Open %@": the footer (never pressed).
    public static let newSession = "New AI Session"
    public static let openAppPrefix = "Open "
    /// `MenuBarSessionsPanel.panelIdentifier`: the panel window's identifier.
    public static let panelIdentifier = "menuBar.sessions"
    /// `Settings.xcstrings` `settings.general.aiAgents.menuBar`: the switch in Settings > General.
    public static let showInMenuBarSwitch = "Show AI sessions in the menu bar"
    /// `AppSettings.menuBarShowsSessions`.
    public static let showInMenuBarKey = "menuBar.showsSessions"
    /// The parts of `menuBar.row.accessibility` and friends are joined by this (`MenuBarRowAccessibility`).
    public static let partSeparator = ", "

    /// The status item's VoiceOver label after "<app name>: " (`menuBar.icon.none`, `menuBar.icon.label`,
    /// `menuBar.icon.labelAttention`, with the plurals of `menuBar.icon.sessions` and `menuBar.icon.needsYou`).
    public static func iconTail(sessions: Int, needing: Int) -> String {
        guard sessions > 0 else { return "no AI sessions" }
        let count = sessions == 1 ? "1 AI session" : "\(sessions) AI sessions"
        guard needing > 0 else { return count }
        return count + ", " + (needing == 1 ? "1 needs you" : "\(needing) need you")
    }

    /// What follows the counts while account usage shows beside the icon (`menuBar.usage.header` per tool).
    public static let usageParts = [", Claude usage, ", ", Codex usage, "]

    /// Whether `label` is "<non-empty app name>: <tail>" for those counts, with or without the account usage after it.
    public static func iconLabelMatches(_ label: String?, sessions: Int, needing: Int) -> Bool {
        guard let label, let range = label.range(of: ": ") else { return false }
        let tail = iconTail(sessions: sessions, needing: needing)
        let shown = label[range.upperBound...]
        let matches = shown == tail || usageParts.contains { shown.hasPrefix(tail + $0) }
        return !label[..<range.lowerBound].isEmpty && matches
    }

    /// A time part of a row's label: "now", "less than a minute", "4 min", "2 h", "1 h 5 min".
    public static func isDuration(_ part: String) -> Bool {
        if part == now || part == underMinute {
            return true
        }
        let words = part.split(separator: " ").map(String.init)
        let units = stride(from: 1, to: words.count, by: 2).map { words[$0] }
        let numbers = stride(from: 0, to: words.count, by: 2).map { words[$0] }
        let unitsOK = units == ["min"] || units == ["h"] || units == ["h", "min"]
        return words.count.isMultiple(of: 2) && unitsOK && numbers.allSatisfy { Int($0) != nil }
    }
}
