@testable import Kite
import Testing

/// UX2-31: Search Everywhere drops fuzzy matches scattered over the middle of words (`FuzzyMatchSpread`), keeping
/// prefixes, word starts, initials and camelCase humps.
struct SearchEverywhereScatterTests {
    private static func entry(_ path: String...) -> MenuActionEntry {
        MenuActionEntry(path: path, shortcutText: nil, isEnabled: true)
    }

    private let entries = [
        entry("Edit", "Find…"),
        entry("Edit", "Use Selection for Find"),
        entry("Writing Tools", "Make Friendly"),
        entry("Edit", "Move Line Down"),
        entry("View", "Tool Windows", "Changes"),
        entry("View", "Show View Options"),
    ]

    private func titles(_ query: String) -> [String] {
        SearchEverywhereRanking.actions(entries, query: query, recent: []).compactMap { item in
            if case let .action(entry, _) = item {
                return entry.title
            }
            return nil
        }
    }

    @Test func scatteredMatchesAreDropped() {
        #expect(titles("view") == ["Show View Options"])
        #expect(titles("find") == ["Find…", "Use Selection for Find"])
    }

    @Test func prefixesInitialsAndOneMidWordRunStillMatch() {
        #expect(titles("chg") == ["Changes"])
        #expect(titles("svo") == ["Show View Options"], "initials")
        #expect(titles("mld") == ["Move Line Down"])
    }

    @Test func midWordRunsCountRunsThatStartInsideAWord() {
        // "Move Line Down" for "view": v (moVe), i (lIne), e (linE)… every run starts inside a word.
        #expect(FuzzyMatchSpread.midWordRuns(in: "Move Line Down", offsets: [2, 6, 8, 12]) == 4)
        #expect(FuzzyMatchSpread.midWordRuns(in: "Find in Files", offsets: [0, 1, 8]) == 0)
        #expect(FuzzyMatchSpread.midWordRuns(in: "showWritingTools", offsets: [0, 4, 11]) == 0, "camelCase humps")
        #expect(FuzzyMatchSpread.midWordRuns(in: "Changes", offsets: [0, 1, 5]) == 1)
        #expect(!FuzzyMatchSpread.isScattered("Changes", offsets: [0, 1, 5]))
        #expect(FuzzyMatchSpread.isScattered("Make Friendly", offsets: [5, 7, 9, 10]))
    }
}
