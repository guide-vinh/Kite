import CoreKit

/// The Command History card's filter (FR-TERM-21), pure: every space-separated word of the query must occur in the
/// command, ignoring case; the order stays the history's (newest first, no fuzzy reordering: recency is what the user
/// wants here, plan 49 D3).
enum CommandHistoryFilter {
    static func entries(_ entries: [CommandHistoryEntry], matching query: String) -> [CommandHistoryEntry] {
        let words = query.split(whereSeparator: \.isWhitespace)
        guard !words.isEmpty else {
            return entries
        }
        return entries.filter { entry in
            words.allSatisfy { entry.command.range(of: $0, options: .caseInsensitive) != nil }
        }
    }
}
