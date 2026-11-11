import Foundation

/// The carets and selections of a multi-caret editor (step 44 item 4), a pure value the text view only draws and
/// routes: sorted by start, never overlapping, never empty.
///
/// Carets that meet merge: two carets at one offset, overlapping selections, or a caret inside or at the edge of a
/// selection (two selections that only touch stay apart). `primary` is the caret the user added last (⌥-click, Select
/// Next Occurrence) or the last range of a rectangular selection: Escape returns to it, the bracket highlight and the
/// current-line band follow it, and AppKit's own selection is it (`EditorTextView+Carets`).
public struct CaretSet: Equatable, Sendable {
    /// The carets in text order.
    public private(set) var carets: [Caret]
    /// Index of the primary caret in `carets`.
    public private(set) var primaryIndex: Int

    /// `carets` sorted and merged; `primary` is an index into `carets` as given (default: the last one). No carets
    /// is one caret at the start.
    public init(_ carets: [Caret], primary: Int? = nil) {
        guard !carets.isEmpty else {
            self.carets = [Caret(at: 0)]
            primaryIndex = 0
            return
        }
        let primaryInput = min(max(primary ?? carets.count - 1, 0), carets.count - 1)
        (self.carets, primaryIndex) = Self.normalized(carets, primary: primaryInput)
    }

    /// One selection per range (heads at the ends).
    public init(ranges: [NSRange], primary: Int? = nil) {
        self.init(ranges.map(Caret.init(range:)), primary: primary)
    }

    public var primary: Caret {
        carets[primaryIndex]
    }

    /// The selected ranges in text order.
    public var ranges: [NSRange] {
        carets.map(\.range)
    }

    public var count: Int {
        carets.count
    }

    /// `true` with more than one caret.
    public var isMultiple: Bool {
        carets.count > 1
    }

    /// The primary caret alone (Escape, a line action, a command that works on one caret).
    public var collapsedToPrimary: CaretSet {
        CaretSet([primary])
    }

    /// `caret` added as the new primary (merged with any caret it meets).
    public func adding(_ caret: Caret) -> CaretSet {
        CaretSet(carets + [caret], primary: carets.count)
    }

    /// ⌥-click at `offset`: removes the empty caret there when there is one and it is not the only caret, otherwise
    /// adds an empty caret there as the new primary. When the primary is removed, the last caret becomes primary.
    public func toggling(caretAt offset: Int) -> CaretSet {
        guard let index = carets.firstIndex(where: { $0.isEmpty && $0.head == offset }) else {
            return adding(Caret(at: offset))
        }
        guard isMultiple else {
            return self
        }
        var remaining = carets
        remaining.remove(at: index)
        let newPrimary: Int = if index == primaryIndex {
            remaining.count - 1
        } else {
            primaryIndex > index ? primaryIndex - 1 : primaryIndex
        }
        return CaretSet(remaining, primary: newPrimary)
    }

    /// Every caret replaced by `transform(caret)`, then merged; the primary stays the primary.
    public func map(_ transform: (Caret) -> Caret) -> CaretSet {
        CaretSet(carets.map(transform), primary: primaryIndex)
    }

    /// Every offset clamped to a text of `length` units.
    func clamped(toLength length: Int) -> CaretSet {
        map { $0.clamped(toLength: length) }
    }

    /// Sorts `carets` by start and merges the ones that meet; returns the result and the index of the merged caret
    /// holding `carets[primary]`.
    private static func normalized(_ carets: [Caret], primary: Int) -> ([Caret], Int) {
        let order = carets.indices.sorted { lhs, rhs in
            (carets[lhs].start, carets[lhs].end) < (carets[rhs].start, carets[rhs].end)
        }
        var merged: [Caret] = []
        var primaryIndex = 0
        for index in order {
            let caret = carets[index]
            if let last = merged.last, meet(last, caret) {
                merged[merged.count - 1] = union(last, caret)
            } else {
                merged.append(caret)
            }
            if index == primary {
                primaryIndex = merged.count - 1
            }
        }
        return (merged, primaryIndex)
    }

    /// Whether `next` (starting at or after `previous`) overlaps `previous`, or one of them is an empty caret inside or
    /// at the edge of the other.
    private static func meet(_ previous: Caret, _ next: Caret) -> Bool {
        next.start < previous.end || ((previous.isEmpty || next.isEmpty) && next.start <= previous.end)
    }

    /// One caret covering both; a caret that already covers the other is kept as it is (its direction included).
    private static func union(_ lhs: Caret, _ rhs: Caret) -> Caret {
        if lhs.start <= rhs.start, lhs.end >= rhs.end {
            return lhs
        }
        if rhs.start <= lhs.start, rhs.end >= lhs.end {
            return rhs
        }
        let start = min(lhs.start, rhs.start)
        let end = max(lhs.end, rhs.end)
        return rhs.head < rhs.anchor ? Caret(anchor: end, head: start) : Caret(anchor: start, head: end)
    }
}
