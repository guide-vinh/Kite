import Foundation

/// The OSC 8 links behind `TerminalCell.linkID` (TE-SCR-01, TE-SEC-06). One table per emulator, shared by both
/// screens. Id 0 means "no link"; stored links get ids 1 … `maxCount`, which never move (cells are not renumbered).
///
/// Links with an `id=` are shared: the same id and URI give the same link id. Links without one get a new id each
/// time. The table holds at most `maxCount` links; it never evicts on its own: when it is full, the screen frees the
/// ids no cell uses (`compact(keeping:)`) and freed ids are reused, lowest first.
struct TerminalHyperlinkTable: Sendable, Equatable {
    /// Most links held; between 1 and `UInt16.max` (link ids are 16-bit, 0 is "no link").
    let maxCount: Int
    /// The link of id `i + 1` at index `i`; `nil` for a freed id.
    private var entries: [TerminalHyperlink?] = []
    /// Ids of the links that have an `id=`.
    private var sharedIDs: [TerminalHyperlink: UInt16] = [:]
    /// Freed ids, highest first, so `popLast()` reuses the lowest.
    private var freeIDs: [UInt16] = []
    /// Compactions run so far (tests and diagnostics).
    private(set) var compactionCount = 0
    /// Cells written since the last compaction, counted up to `writeCountCap` (see `TerminalScreen+Hyperlinks`).
    private(set) var cellWritesSinceCompaction = 0

    init(maxCount: Int = TerminalLimits.maxHyperlinks) {
        self.maxCount = min(max(maxCount, 1), Int(UInt16.max))
    }

    /// The number of links held.
    var count: Int {
        entries.count - freeIDs.count
    }

    var isFull: Bool {
        count >= maxCount
    }

    /// The link of `id`; `nil` for 0 or an id the table does not hold.
    func link(for id: UInt16) -> TerminalHyperlink? {
        let index = Int(id) - 1
        return index >= 0 && index < entries.count ? entries[index] : nil
    }

    /// The id of an existing shared link equal to `link` (only links with an `id=` are shared).
    func sharedID(for link: TerminalHyperlink) -> UInt16? {
        link.id == nil ? nil : sharedIDs[link]
    }

    /// Stores `link` under a new id; `nil` when the table is full.
    mutating func add(_ link: TerminalHyperlink) -> UInt16? {
        let id: UInt16
        if let free = freeIDs.popLast() {
            id = free
            entries[Int(id) - 1] = link
        } else if entries.count < maxCount {
            entries.append(link)
            id = UInt16(entries.count)
        } else {
            return nil
        }
        if link.id != nil {
            sharedIDs[link] = id
        }
        return id
    }

    /// Frees every id not marked in `used` (indexed by id; index 0 unused).
    mutating func compact(keeping used: [Bool]) {
        for index in entries.indices {
            let id = index + 1
            guard let link = entries[index], id >= used.count || !used[id] else {
                continue
            }
            entries[index] = nil
            if sharedIDs[link] == UInt16(id) {
                sharedIDs[link] = nil
            }
        }
        freeIDs = entries.indices.reversed().filter { entries[$0] == nil }.map { UInt16($0 + 1) }
        compactionCount += 1
        cellWritesSinceCompaction = 0
    }

    /// Counts `count` cells written, stopping at `cap` so the counter never overflows.
    mutating func noteCellWrites(_ count: Int, cap: Int) {
        if cellWritesSinceCompaction < cap {
            cellWritesSinceCompaction += count
        }
    }

    /// The ids in use, ascending.
    var ids: [UInt16] {
        entries.indices.filter { entries[$0] != nil }.map { UInt16($0 + 1) }
    }
}
