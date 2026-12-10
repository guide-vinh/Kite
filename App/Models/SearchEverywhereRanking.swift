import CoreKit
import FileSystemKit

/// Search Everywhere's filtering and ranking of actions and settings, and its grouping into sections (pure). Names are
/// matched with Quick Open's fuzzy matcher (`FuzzyMatcher`), so highlights read the same as file rows.
enum SearchEverywhereRanking {
    /// A Settings control as the Settings tab searches it: its label and its keywords (including its tab's name).
    struct SettingsCandidate: Equatable, Sendable {
        let control: SettingsControl
        let title: String
        let tabTitle: String
        let keywords: String
    }

    /// The actions matching `query`, best first (ties in menu order). An empty query lists the recently run actions
    /// (`recent`, most recent first) and then, unless `onlyRecent`, every other action in menu order.
    static func actions(
        _ entries: [MenuActionEntry],
        query: String,
        recent: [[String]],
        onlyRecent: Bool = false,
        limit: Int = Limits.searchEverywhereMaxRowsPerKind
    ) -> [SearchEverywhereItem] {
        let matcher = FuzzyMatcher(query: query)
        guard !matcher.isEmpty else {
            let recentEntries = recent.compactMap { path in entries.first { $0.path == path } }
            let others = onlyRecent ? [] : entries.filter { !recent.contains($0.path) }
            return (recentEntries + others).prefix(limit).map { .action($0, highlights: []) }
        }
        let matches = entries.compactMap { entry in match(entry.title, matcher).map { (entry, $0) } }
        return ranked(matches.map { (score: $0.1.score, item: SearchEverywhereItem.action(
            $0.0, highlights: HighlightedText.ranges(fromOffsets: $0.1.matchedOffsets)
        )) }, limit: limit)
    }

    /// The Settings controls matching `query`: matches of the label first (best first, highlighted), then controls
    /// found only by their keywords; ties in catalog order. An empty query lists every control in catalog order.
    static func settings(
        _ candidates: [SettingsCandidate],
        query: String,
        limit: Int = Limits.searchEverywhereMaxRowsPerKind
    ) -> [SearchEverywhereItem] {
        let matcher = FuzzyMatcher(query: query)
        guard !matcher.isEmpty else {
            return candidates.prefix(limit).map { item($0, highlights: []) }
        }
        let byTitle = candidates.compactMap { candidate in
            match(candidate.title, matcher).map {
                (
                    score: $0.score,
                    item: item(candidate, highlights: HighlightedText.ranges(fromOffsets: $0.matchedOffsets))
                )
            }
        }
        let byKeywords = candidates.filter { match($0.title, matcher) == nil }.compactMap { candidate in
            match(candidate.keywords, matcher).map { (score: $0.score, item: item(candidate, highlights: [])) }
        }
        return Array((ranked(byTitle, limit: limit) + ranked(byKeywords, limit: limit)).prefix(limit))
    }

    /// The sections of `tab`: one section of that kind, or, for the All tab, each non-empty kind (files, actions,
    /// settings) cut to `allTabLimit` rows.
    static func sections(
        tab: SearchEverywhereTab,
        files: [SearchEverywhereItem],
        actions: [SearchEverywhereItem],
        settings: [SearchEverywhereItem],
        allTabLimit: Int = Limits.searchEverywhereAllTabRowsPerKind
    ) -> [SearchEverywhereSection] {
        switch tab {
        case .files: [SearchEverywhereSection(kind: .files, items: files)]
        case .actions: [SearchEverywhereSection(kind: .actions, items: actions)]
        case .settings: [SearchEverywhereSection(kind: .settings, items: settings)]
        case .all:
            [(SearchEverywhereTab.files, files), (.actions, actions), (.settings, settings)]
                .filter { !$0.1.isEmpty }
                .map { SearchEverywhereSection(kind: $0.0, items: Array($0.1.prefix(allTabLimit))) }
        }
    }

    private static func item(_ candidate: SettingsCandidate, highlights: [Range<Int>]) -> SearchEverywhereItem {
        .setting(candidate.control, title: candidate.title, tabTitle: candidate.tabTitle, highlights: highlights)
    }

    /// A fuzzy match of `text`, unless its characters are scattered over the middle of words (`FuzzyMatchSpread`).
    private static func match(_ text: String, _ matcher: FuzzyMatcher) -> FuzzyMatch? {
        matcher.match(FuzzyCandidate(entry: IndexedEntry(relativePath: text, isDirectory: false)))
            .flatMap { FuzzyMatchSpread.isScattered(text, offsets: $0.matchedOffsets) ? nil : $0 }
    }

    /// Best score first; equal scores keep their input order.
    private static func ranked(
        _ scored: [(score: Int, item: SearchEverywhereItem)],
        limit: Int
    ) -> [SearchEverywhereItem] {
        scored.indices
            .sorted { scored[$0].score != scored[$1].score ? scored[$0].score > scored[$1].score : $0 < $1 }
            .prefix(limit)
            .map { scored[$0].item }
    }
}
