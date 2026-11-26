import Foundation

/// The shell marks of the scrollback lines that carry any, by absolute line number, oldest first (brief 49 fix round
/// 2, S1). Kept next to the scrollback so the prompt records never need a walk over every scrollback line:
///
/// - a line entering the scrollback adds its entry (O(1));
/// - lines the caps drop leave it from the front (`dropLines(before:)`, amortized O(1));
/// - ED 3, RIS and Clear Terminal empty it;
/// - only a reflow, which renumbers the scrollback, rebuilds it from the lines (`rebuildCount` counts those walks).
struct TerminalScrollbackMarkIndex: Sendable {
    struct Entry: Sendable, Equatable {
        let line: Int
        var marks: TerminalShellRowMarks
    }

    /// Dropped entries are removed from storage once there are at least this many and they are half of it.
    private static let compactionThreshold = 1024

    private var storage: ContiguousArray<Entry> = []
    /// Entries before `head` were dropped.
    private var head = 0
    /// Full walks over the scrollback lines so far (tests: a feed without marks walks nothing).
    private(set) var rebuildCount = 0

    /// The entries still in the scrollback.
    var entries: ArraySlice<Entry> {
        storage[head...]
    }

    /// Notes `marks` of the line that just entered the scrollback as `line`; nothing for a line without marks.
    mutating func append(line: Int, marks: TerminalShellRowMarks) {
        guard !marks.isEmpty else {
            return
        }
        storage.append(Entry(line: line, marks: marks))
    }

    /// Forgets the entries of lines older than `firstLine` (the caps dropped them).
    mutating func dropLines(before firstLine: Int) {
        while head < storage.count, storage[head].line < firstLine {
            head += 1
        }
        if head >= Self.compactionThreshold, head * 2 >= storage.count {
            storage.removeFirst(head)
            head = 0
        }
    }

    mutating func removeAll() {
        storage.removeAll()
        head = 0
    }

    /// Rebuilds the index from `lines`, whose first line is `firstLine` (after a reflow).
    mutating func rebuild(from lines: some Sequence<TerminalScrollbackLine>, firstLine: Int) {
        rebuildCount += 1
        removeAll()
        for (offset, line) in lines.enumerated() {
            append(line: firstLine + offset, marks: line.shellMarks)
        }
    }

    /// Applies `change` to the marks of every entry at or after `line` that holds a pending agent turn (G7); returns
    /// the lines changed, oldest first.
    mutating func settlePendingAgentTurns(
        atOrAfter line: Int, _ change: (inout TerminalShellRowMarks) -> Void
    ) -> [Int] {
        var changed: [Int] = []
        for position in firstIndex(atOrAfter: line) ..< storage.count where storage[position].marks.isPendingAgentTurn {
            change(&storage[position].marks)
            changed.append(storage[position].line)
        }
        return changed
    }

    /// The position in `entries` of the first entry at or after `line`.
    func firstIndex(atOrAfter line: Int) -> Int {
        var low = head
        var high = storage.count
        while low < high {
            let middle = (low + high) / 2
            if storage[middle].line < line {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
