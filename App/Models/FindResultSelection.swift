import CoreKit

/// Moving the selection over Find in Files results: only result lines are selectable (file headers are skipped), in
/// list order across files. Pure.
enum FindResultSelection {
    /// Every result line in list order.
    static func lines(in groups: [FindResultGroup]) -> [FindLineID] {
        groups.flatMap { group in
            group.matches.map { FindLineID(path: group.relativePath, line: $0.line) }
        }
    }

    /// The selection after the results changed: `current` while it is still listed, else the first line (`nil`
    /// without results).
    static func reconciled(_ current: FindLineID?, in groups: [FindResultGroup]) -> FindLineID? {
        let lines = lines(in: groups)
        if let current, lines.contains(current) {
            return current
        }
        return lines.first
    }

    /// The selection `delta` lines from `current` (↑ is -1, ↓ is +1), stopping at the first and last line. Without a
    /// listed selection, ↓ selects the first line and ↑ the last.
    static func moved(_ current: FindLineID?, by delta: Int, in groups: [FindResultGroup]) -> FindLineID? {
        let lines = lines(in: groups)
        guard !lines.isEmpty else {
            return nil
        }
        guard let current, let index = lines.firstIndex(of: current) else {
            return delta < 0 ? lines.last : lines.first
        }
        return lines[min(max(index + delta, 0), lines.count - 1)]
    }

    /// The match `id` names, if it is listed.
    static func match(for id: FindLineID?, in groups: [FindResultGroup]) -> ContentSearchMatch? {
        guard let id, let group = groups.first(where: { $0.relativePath == id.path }) else {
            return nil
        }
        return group.matches.first { $0.line == id.line }
    }
}
