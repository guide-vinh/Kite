import Foundation
@testable import Kite
import Testing

/// The `ProjectRail` string table ships complete English and Vietnamese tables (plain strings and the plural
/// variations, compiled to `.stringsdict`).
struct ProjectRailLocalizationTests {
    private static let tableName = "ProjectRail"
    /// Every key the rail uses.
    private static let keys: Set<String> = [
        "projectRail.label", "projectRail.tile.hint", "projectRail.accessibility.current",
        "projectRail.accessibility.branch", "projectRail.accessibility.terminal", "projectRail.accessibility.claude",
        "projectRail.accessibility.bell",
        "projectRail.accessibility.separator", "projectRail.status.changes", "projectRail.popover.noChanges",
        "projectRail.popover.terminalRunning", "projectRail.popover.noTerminal", "projectRail.popover.claudeRunning",
        "projectRail.popover.clickToSwitch", "projectRail.popover.current", "projectRail.menu.switchTo",
        "projectRail.menu.revealInFinder", "projectRail.menu.copyPath", "projectRail.menu.moveUp",
        "projectRail.menu.moveDown", "projectRail.menu.closeProject", "projectRail.menu.removeWorktree",
        "projectRail.action.closeProject",
        "projectRail.footer.openFolder", "projectRail.footer.recent", "projectRail.recent.empty",
        "projectRail.recent.clear", "projectRail.command.emptySlot",
        "projectRail.coordinator", "projectRail.coordinator.help", // Step 52: the coordinator tile.
        // HUBINTRO: the coordinator's introduction.
        "coordinator.intro.title", "coordinator.intro.what", "coordinator.intro.how",
        "coordinator.intro.startExplanation", "coordinator.intro.folderLabel", "coordinator.intro.noFolder",
        "coordinator.intro.change", "coordinator.intro.change.help", "coordinator.intro.cancel",
        "coordinator.intro.start",
        // Brief 28b: expanded rail, colours, reordering.
        "projectRail.row.changed", "projectRail.row.separator", "projectRail.announcement.moved",
        "projectRail.header.title", "projectRail.header.openCount", "projectRail.footer.expand",
        "projectRail.footer.collapse", "projectRail.command.expand", "projectRail.command.collapse",
        "projectRail.menu.color", "projectRail.color.automatic", "projectRail.color.sky", "projectRail.color.fern",
        "projectRail.color.paper", "projectRail.color.dusk", "projectRail.color.violet", "projectRail.color.teal",
        "projectRail.color.graphite",
        // Brief 43 B3: the bell glyph's tooltip.
        "projectRail.help.bell",
        // Step 50 A2 / A3: Codex and "needs you".
        "projectRail.accessibility.codex", "projectRail.accessibility.needsYou", "projectRail.popover.codexRunning",
        "projectRail.help.needsYou",
        // UX2-16: the overflowing rail's "+N" control.
        "projectRail.more.count", "projectRail.more.expanded", "projectRail.more.help",
        // G5-C: linked worktrees on the rail.
        "projectRail.accessibility.worktree", "projectRail.row.worktree",
    ]

    private func table(_ type: String, for language: String) throws -> [String: Any] {
        let path = try #require(Bundle.main.path(
            forResource: Self.tableName, ofType: type, inDirectory: nil, forLocalization: language
        ), "no \(Self.tableName).\(type) for \(language)")
        return try #require(NSDictionary(contentsOfFile: path) as? [String: Any])
    }

    private func keys(for language: String) throws -> Set<String> {
        try Set(table("strings", for: language).keys).union(table("stringsdict", for: language).keys)
    }

    @Test(arguments: ["en", "vi"])
    func everyKeyIsTranslated(language: String) throws {
        #expect(try keys(for: language) == Self.keys)
        let strings = try table("strings", for: language)
        for (key, value) in strings {
            let text = try #require(value as? String)
            #expect(!text.isEmpty, "\(language) \(key)")
            #expect(text != key, "\(language) \(key) has no text")
        }
    }

    @Test func pluralVariations() throws {
        let english = try LocalizationBundle.bundle(for: "en")
        let vietnamese = try LocalizationBundle.bundle(for: "vi")
        let en = Locale(identifier: "en")
        let vi = Locale(identifier: "vi")
        #expect(ProjectRailAccessibility.changes(1, bundle: english, locale: en) == "1 uncommitted change")
        #expect(ProjectRailAccessibility.changes(2, bundle: english, locale: en) == "2 uncommitted changes")
        #expect(ProjectRailAccessibility.changes(1, bundle: vietnamese, locale: vi) == "1 thay đổi chưa commit")
        #expect(ProjectRailAccessibility.changes(5, bundle: vietnamese, locale: vi) == "5 thay đổi chưa commit")
        let openCount = { (count: Int, bundle: Bundle, locale: Locale) in
            String(
                localized: "projectRail.header.openCount", defaultValue: "\(count) open",
                table: "ProjectRail", bundle: bundle, locale: locale
            )
        }
        #expect(openCount(1, english, en) == "1 open")
        #expect(openCount(6, english, en) == "6 open")
        #expect(openCount(6, vietnamese, vi) == "6 đang mở")
    }
}
