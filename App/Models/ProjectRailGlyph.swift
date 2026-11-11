import Foundation

/// A project's status glyphs in an expanded rail row and a project switcher row (`ProjectRailRowGlyphs`), in their
/// order, with the tooltip each shows (FR-PRJ-10). A collapsed tile's badges are too small to hover one by one: the
/// tile's tooltip lists them all (`tileHelp`). `bundle` selects the string table (the view passes its `\.locale`'s
/// `.lproj`, `LocalizedBundle`); `locale` formats the count.
enum ProjectRailGlyph: Sendable, Equatable, CaseIterable {
    /// Uncommitted changes (the dirty dot).
    case dirty
    /// A terminal job runs.
    case terminal
    /// Claude runs in a terminal.
    case claude
    /// A terminal tab rang its bell and was not looked at yet.
    case bell

    private static let table = "ProjectRail"

    /// The glyphs that apply to `item`, in drawing order.
    static func glyphs(for item: ProjectRailItem) -> [Self] {
        allCases.filter { $0.applies(to: item) }
    }

    /// The tooltip of a collapsed tile: one line per state that applies ("12 uncommitted changes", "Terminal
    /// running", "Claude running", "Terminal bell rang"); `nil` when none does.
    static func tileHelp(for item: ProjectRailItem, bundle: Bundle = .main, locale: Locale = .current) -> String? {
        let lines = glyphs(for: item).map { $0.help(for: item, bundle: bundle, locale: locale) }
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    /// What the glyph means for `item` ("12 uncommitted changes", "Terminal bell rang").
    func help(for item: ProjectRailItem, bundle: Bundle = .main, locale: Locale = .current) -> String {
        switch self {
        case .dirty:
            ProjectRailAccessibility.changes(item.changedFileCount, bundle: bundle, locale: locale)
        case .terminal:
            String(localized: "projectRail.popover.terminalRunning", table: Self.table, bundle: bundle, locale: locale)
        case .claude:
            String(localized: "projectRail.popover.claudeRunning", table: Self.table, bundle: bundle, locale: locale)
        case .bell:
            String(localized: "projectRail.help.bell", table: Self.table, bundle: bundle, locale: locale)
        }
    }

    private func applies(to item: ProjectRailItem) -> Bool {
        switch self {
        case .dirty: item.isDirty
        case .terminal: item.isTerminalRunning
        case .claude: item.claude == .running
        case .bell: item.hasBellMark
        }
    }
}
