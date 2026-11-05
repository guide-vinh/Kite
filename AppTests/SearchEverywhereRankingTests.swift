@testable import Kite
import Testing

/// Search Everywhere's ranking (pure): fuzzy action and Settings matches with highlights, recent actions first for an
/// empty query, keyword-only Settings matches after label matches, and the All tab's grouping.
struct SearchEverywhereRankingTests {
    private static let entries = [
        MenuActionEntry(path: ["Edit", "Find…"], shortcutText: "⌘F", isEnabled: true),
        MenuActionEntry(path: ["Edit", "Find in Files…"], shortcutText: "⇧⌘F", isEnabled: true),
        MenuActionEntry(path: ["View", "Bigger"], shortcutText: "⌃⇧=", isEnabled: false),
        MenuActionEntry(path: ["File", "Save"], shortcutText: "⌘S", isEnabled: true),
    ]

    private static func paths(_ items: [SearchEverywhereItem]) -> [[String]] {
        items.compactMap { item in
            if case let .action(entry, _) = item {
                return entry.path
            }
            return nil
        }
    }

    @Test func actionsMatchFuzzilyBestFirstWithHighlights() throws {
        let items = SearchEverywhereRanking.actions(Self.entries, query: "find", recent: [])
        #expect(Self.paths(items) == [["Edit", "Find…"], ["Edit", "Find in Files…"]])
        guard case let .action(_, highlights) = try #require(items.first) else {
            Issue.record("not an action")
            return
        }
        #expect(highlights == [0 ..< 4])
        #expect(SearchEverywhereRanking.actions(Self.entries, query: "fif", recent: []).count == 1)
        #expect(SearchEverywhereRanking.actions(Self.entries, query: "zzz", recent: []).isEmpty)
    }

    @Test func disabledActionsAreListedWithTheirState() throws {
        let item = try #require(SearchEverywhereRanking.actions(Self.entries, query: "bigger", recent: []).first)
        guard case let .action(entry, _) = item else {
            Issue.record("not an action")
            return
        }
        #expect(!entry.isEnabled)
        #expect(entry.menuTitle == "View")
        #expect(entry.shortcutText == "⌃⇧=")
    }

    @Test func anEmptyQueryListsRecentActionsFirst() {
        let recent = [["File", "Save"], ["Gone", "Item"], ["Edit", "Find in Files…"]]
        let all = SearchEverywhereRanking.actions(Self.entries, query: " ", recent: recent)
        #expect(Self.paths(all) == [
            ["File", "Save"], ["Edit", "Find in Files…"], ["Edit", "Find…"], ["View", "Bigger"],
        ])
        let onlyRecent = SearchEverywhereRanking.actions(Self.entries, query: "", recent: recent, onlyRecent: true)
        #expect(Self.paths(onlyRecent) == [["File", "Save"], ["Edit", "Find in Files…"]])
        #expect(SearchEverywhereRanking.actions(Self.entries, query: "", recent: [], limit: 2).count == 2)
    }

    private static let settings = [
        SearchEverywhereRanking.SettingsCandidate(
            control: .showHiddenFiles, title: "Show hidden files", tabTitle: "General", keywords: "General dotfiles"
        ),
        SearchEverywhereRanking.SettingsCandidate(
            control: .theme, title: "Theme", tabTitle: "Appearance", keywords: "Appearance colors hidden"
        ),
        SearchEverywhereRanking.SettingsCandidate(
            control: .terminalFont, title: "Font", tabTitle: "Terminal", keywords: "Terminal monospaced"
        ),
    ]

    private static func controls(_ items: [SearchEverywhereItem]) -> [SettingsControl] {
        items.compactMap { item in
            if case let .setting(control, _, _, _) = item {
                return control
            }
            return nil
        }
    }

    @Test func settingsMatchTheLabelFirstThenTheKeywords() throws {
        let items = SearchEverywhereRanking.settings(Self.settings, query: "hidden")
        #expect(Self.controls(items) == [.showHiddenFiles, .theme])
        guard case let .setting(_, title, tabTitle, highlights) = try #require(items.first),
              case let .setting(_, _, _, keywordHighlights) = try #require(items.last)
        else {
            Issue.record("not settings")
            return
        }
        #expect(title == "Show hidden files")
        #expect(tabTitle == "General")
        #expect(highlights == [5 ..< 11])
        #expect(keywordHighlights.isEmpty, "a keyword match highlights nothing in the label")
        #expect(Self.controls(SearchEverywhereRanking.settings(Self.settings, query: "terminal")) == [.terminalFont])
        #expect(Self.controls(SearchEverywhereRanking.settings(Self.settings, query: "")) == [
            .showHiddenFiles, .theme, .terminalFont,
        ])
    }

    @Test func theAllTabGroupsNonEmptyKindsAndCutsEach() {
        let files = (0 ..< 3).map { _ in SearchEverywhereItem.action(Self.entries[0], highlights: []) }
        let actions = SearchEverywhereRanking.actions(Self.entries, query: "", recent: [])
        let sections = SearchEverywhereRanking.sections(
            tab: .all, files: [], actions: actions, settings: files, allTabLimit: 2
        )
        #expect(sections.map(\.kind) == [.actions, .settings])
        #expect(sections.map(\.items.count) == [2, 2])
        let single = SearchEverywhereRanking.sections(tab: .actions, files: [], actions: actions, settings: [])
        #expect(single.map(\.kind) == [.actions])
        #expect(single.first?.items.count == Self.entries.count)
        let empty = SearchEverywhereRanking.sections(tab: .files, files: [], actions: actions, settings: [])
        #expect(empty.map(\.items.count) == [0], "a single tab keeps its (empty) section")
    }
}
