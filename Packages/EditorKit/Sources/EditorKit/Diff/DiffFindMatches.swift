import Foundation

/// The find bar's matches in one column, in text order: which ones touch a row, and which comes next from a place.
struct DiffFindMatches: Equatable {
    private let ranges: [NSRange]

    init(_ ranges: [NSRange] = []) {
        self.ranges = ranges.filter { $0.length > 0 }.sorted { $0.location < $1.location }
    }

    var isEmpty: Bool {
        ranges.isEmpty
    }

    var count: Int {
        ranges.count
    }

    func contains(_ range: NSRange) -> Bool {
        let index = firstIndex(endingAfter: range.location)
        return index < ranges.count && ranges[index] == range
    }

    /// The first match starting at or after `location`, else the first of all: find wraps around.
    func first(atOrAfter location: Int) -> NSRange? {
        ranges.first { $0.location >= location } ?? ranges.first
    }

    /// The matches with text inside `range`.
    func overlapping(_ range: NSRange) -> ArraySlice<NSRange> {
        let start = firstIndex(endingAfter: range.location)
        let end = ranges[start...].firstIndex { $0.location >= NSMaxRange(range) } ?? ranges.endIndex
        return ranges[start ..< end]
    }

    /// Matches do not overlap, so their ends are in order too.
    private func firstIndex(endingAfter location: Int) -> Int {
        var low = 0
        var high = ranges.count
        while low < high {
            let middle = (low + high) / 2
            if NSMaxRange(ranges[middle]) > location {
                high = middle
            } else {
                low = middle + 1
            }
        }
        return low
    }
}
