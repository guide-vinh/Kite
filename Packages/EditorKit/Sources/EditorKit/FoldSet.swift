/// The folded regions of one document (pure): each fold is the UTF-16 range it hides (`FoldRegion.hidden`); folds
/// nest or stand apart. `hidden` is their union, what the editor does not draw.
struct FoldSet: Sendable, Equatable {
    /// The folds, ascending by start (a longer one first at the same start), without duplicates.
    private(set) var folds: [Range<Int>] = []
    /// The union of `folds`: disjoint ascending ranges. Two folds that only touch stay two ranges (each shows its
    /// own placeholder).
    private(set) var hidden: [Range<Int>] = []

    init(folds: [Range<Int>] = []) {
        self.folds = folds
        normalize()
    }

    var isEmpty: Bool {
        folds.isEmpty
    }

    func contains(_ fold: Range<Int>) -> Bool {
        folds.contains(fold)
    }

    mutating func insert(_ newFolds: [Range<Int>]) {
        folds += newFolds.filter { !$0.isEmpty }
        normalize()
    }

    mutating func remove(_ removed: [Range<Int>]) {
        let set = Set(removed)
        folds.removeAll { set.contains($0) }
        normalize()
    }

    mutating func removeAll() {
        folds = []
        hidden = []
    }

    /// The hidden range holding `offset` (`lowerBound <= offset < upperBound`), or `nil` when it is drawn.
    func hiddenRange(containing offset: Int) -> Range<Int>? {
        let index = firstHidden(endingAfter: offset)
        guard index < hidden.count, hidden[index].lowerBound <= offset else {
            return nil
        }
        return hidden[index]
    }

    func isHidden(_ offset: Int) -> Bool {
        hiddenRange(containing: offset) != nil
    }

    /// The hidden ranges that intersect `range`, ascending.
    func hidden(intersecting range: Range<Int>) -> ArraySlice<Range<Int>> {
        let start = firstHidden(endingAfter: range.lowerBound)
        var end = start
        while end < hidden.count, hidden[end].lowerBound < range.upperBound {
            end += 1
        }
        return hidden[start ..< end]
    }

    /// The folds a caret (or a selection's end) at `offset` would be hidden in: `lowerBound < offset < upperBound`.
    /// A caret right before a placeholder (at a fold's start) or right after it (at its end) is drawn.
    func folds(around offset: Int) -> [Range<Int>] {
        guard let union = hiddenRange(containing: offset), union.lowerBound < offset else {
            return []
        }
        return folds.filter { $0.lowerBound < offset && offset < $0.upperBound }
    }

    /// The folds an edit of `range` (in the text before the edit) is inside or touches.
    func folds(touching range: Range<Int>) -> [Range<Int>] {
        folds.filter { $0.lowerBound <= range.upperBound && range.lowerBound <= $0.upperBound }
    }

    /// Updates the folds for `range` (in the text before the edit) replaced by `newLength` units: the folds the edit
    /// touches are dropped (returned, in the old text's offsets), the folds after it move with their text.
    @discardableResult
    mutating func applyEdit(replacing range: Range<Int>, newLength: Int) -> [Range<Int>] {
        let delta = newLength - range.count
        var dropped: [Range<Int>] = []
        var kept: [Range<Int>] = []
        for fold in folds {
            if fold.upperBound < range.lowerBound {
                kept.append(fold)
            } else if fold.lowerBound > range.upperBound {
                kept.append(fold.lowerBound + delta ..< fold.upperBound + delta)
            } else {
                dropped.append(fold)
            }
        }
        guard !dropped.isEmpty || delta != 0 else {
            return []
        }
        folds = kept // Still sorted: the folds after the edit all moved by the same amount.
        rebuildHidden()
        return dropped
    }

    /// Sorts, removes duplicates and computes `hidden`.
    private mutating func normalize() {
        folds = Array(Set(folds)).sorted {
            $0.lowerBound != $1.lowerBound ? $0.lowerBound < $1.lowerBound : $0.upperBound > $1.upperBound
        }
        rebuildHidden()
    }

    private mutating func rebuildHidden() {
        hidden = []
        for fold in folds {
            if let last = hidden.last, fold.lowerBound < last.upperBound {
                hidden[hidden.count - 1] = last.lowerBound ..< max(last.upperBound, fold.upperBound)
            } else {
                hidden.append(fold)
            }
        }
    }

    /// The index of the first hidden range whose end is after `offset` (binary search).
    private func firstHidden(endingAfter offset: Int) -> Int {
        var low = 0
        var high = hidden.count
        while low < high {
            let middle = (low + high) / 2
            if hidden[middle].upperBound <= offset {
                low = middle + 1
            } else {
                high = middle
            }
        }
        return low
    }
}
