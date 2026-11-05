import Foundation

/// Which rows the layer's recent updates drew (brief T17-mem), so that the surface an update draws into next takes
/// from the shown surface only the rows in which the two differ, instead of every pixel. Each update gets a
/// generation; a surface remembers the generation whose pixels it holds (`TerminalBackingStore.generation`). Bounded:
/// a surface older than the history is copied in full.
struct TerminalLayerCopyHistory {
    /// The generation of the latest update; 0 before any.
    private(set) var generation = 0
    /// The rows each recent update drew, oldest first; nil for an update that moved or redrew every row (a shift, a
    /// full draw), after which nothing older can be patched.
    private var entries: [(generation: Int, rows: IndexSet?)] = []
    /// Most updates remembered.
    let capacity: Int

    init(capacity: Int) {
        self.capacity = capacity
    }

    /// Records an update that drew `rows` (nil: every pixel may have changed); returns its generation.
    @discardableResult
    mutating func record(_ rows: IndexSet?) -> Int {
        generation += 1
        entries.append((generation, rows))
        if entries.count > capacity {
            entries.removeFirst(entries.count - capacity)
        }
        return generation
    }

    /// The rows in which a surface holding generation `held`'s pixels differs from one holding `current`'s: the
    /// union of the rows drawn by the updates after `held` up to `current`. Nil (copy everything) when either is
    /// unknown (a new surface), `held` is newer, or an update in between was a shift or a full draw or is no longer
    /// remembered.
    func rowsChanged(since held: Int?, upTo current: Int?) -> IndexSet? {
        guard let held, let current, held <= current else {
            return nil
        }
        var rows = IndexSet()
        for generation in held + 1 ..< current + 1 {
            guard let entry = entries.first(where: { $0.generation == generation }), let drawn = entry.rows else {
                return nil
            }
            rows.formUnion(drawn)
        }
        return rows
    }
}
