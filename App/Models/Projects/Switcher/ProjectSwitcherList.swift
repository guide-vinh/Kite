import CoreKit
import FileSystemKit
import Foundation

/// The project quick switcher's sections (project switcher spec §3, §4). Pure: no AppKit, no I/O.
///
/// Empty query: the open projects most recently activated first, those not activated yet in rail order, the current
/// project last, so ⌃⌘P ↩ goes back to the previous project; then the recents in their own order without the open ones.
/// With a query the sections stay and each is ranked by Quick Open's matcher (`FuzzyMatcher`) over the `~`-path, best
/// first, ties in the empty query's order. A section without rows is left out.
enum ProjectSwitcherList {
    /// - Parameters:
    ///   - open: the open projects in rail order (which also gives their ⌥⌘ slots).
    ///   - recents: the recent projects, most recent first.
    ///   - current: the project of the window showing the card.
    static func sections(
        open: [ProjectRailItem],
        recents: [RecentProjectItem],
        current: URL,
        activation: ProjectActivationOrder,
        query: String
    ) -> [ProjectSwitcherSection] {
        let openPaths = Set(open.map { ProjectAvatarColor.pathKey(of: $0.url) })
        let recentRows = recents
            .filter { !openPaths.contains(ProjectAvatarColor.pathKey(of: $0.url)) }
            .map(ProjectSwitcherRow.init(recent:))
        let matcher = FuzzyMatcher(query: query)
        let candidates: [(ProjectSwitcherSection.Kind, [ProjectSwitcherRow])] = [
            (.open, openRows(open, current: current, activation: activation)), (.recent, recentRows),
        ]
        return candidates.compactMap { kind, rows in
            let shown = matcher.isEmpty ? rows : ranked(rows, matcher: matcher)
            return shown.isEmpty ? nil : ProjectSwitcherSection(kind: kind, rows: shown)
        }
    }

    /// The first row that is not the current project, so ↩ leaves it; the current row when there is nothing else.
    static func initialSelection(in rows: [ProjectSwitcherRow]) -> ProjectSwitcherRow? {
        rows.first { $0.kind != .current } ?? rows.first
    }

    private static func openRows(
        _ open: [ProjectRailItem],
        current: URL,
        activation: ProjectActivationOrder
    ) -> [ProjectSwitcherRow] {
        let railOrder = open.map(\.url)
        let items = Dictionary(open.map { ($0.url, $0) }, uniquingKeysWith: { first, _ in first })
        let others = activation.ordered(railOrder).filter { $0 != current }
        return (others + railOrder.filter { $0 == current }).compactMap { url in
            items[url].map { item in
                let slot = railOrder.firstIndex(of: url).flatMap {
                    ProjectShortcutSlot.slot(forIndex: $0, count: railOrder.count)
                }
                return ProjectSwitcherRow(openItem: item, isCurrent: url == current, shortcutSlot: slot)
            }
        }
    }

    private static func ranked(_ rows: [ProjectSwitcherRow], matcher: FuzzyMatcher) -> [ProjectSwitcherRow] {
        let matches = rows.compactMap { row in
            matcher.match(candidate(for: row)).map { (row: row, match: $0) }
        }
        let order = matches.indices.sorted { lhs, rhs in
            let (left, right) = (matches[lhs].match.score, matches[rhs].match.score)
            return left != right ? left > right : lhs < rhs
        }
        return order.map { highlighted(matches[$0].row, match: matches[$0].match) }
    }

    /// The text a row is matched on: its `~`-path, ending in its name (the home folder's path, "~", does not).
    private static func candidate(for row: ProjectSwitcherRow) -> FuzzyCandidate {
        let text = row.path.hasSuffix("/\(row.name)") ? row.path : "\(row.path)/\(row.name)"
        return FuzzyCandidate(entry: IndexedEntry(relativePath: text, isDirectory: true))
    }

    /// `row` with the match split as Quick Open splits it, between the folder and the name.
    private static func highlighted(_ row: ProjectSwitcherRow, match: FuzzyMatch) -> ProjectSwitcherRow {
        let split = QuickOpenRow(match: match, url: row.url)
        var result = row
        result.nameHighlights = split.nameHighlights
        result.pathHighlights = split.folderHighlights
        return result
    }
}
