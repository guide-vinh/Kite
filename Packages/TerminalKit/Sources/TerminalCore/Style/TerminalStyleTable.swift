import Foundation

/// Interns `TerminalStyle` values behind the 32-bit `TerminalCell.styleID` (ADR 0031 D4). One table per emulator,
/// shared by the normal and alternate screens; id 0 is always `TerminalStyle.default`.
///
/// The table holds at most `maxCount` styles (`TerminalLimits.maxStyles`). It never evicts on its own: when it is
/// full, the screen compacts it to the ids its cells and cursors still use (`compact(keeping:)`), and when that
/// frees nothing a new style falls back to id 0 (see `TerminalScreen.internStyle(_:)`).
struct TerminalStyleTable: Sendable {
    private(set) var styles: ContiguousArray<TerminalStyle> = [.default]
    private(set) var ids: [TerminalStyle: UInt32] = [.default: TerminalCell.defaultStyleID]
    /// Most styles held, including the default; at least 1.
    let maxCount: Int

    /// An empty table (the default style only) holding at most `maxCount` styles (clamped to at least 1).
    init(maxCount: Int = TerminalLimits.maxStyles) {
        self.maxCount = max(maxCount, 1)
    }

    /// The number of styles held, including the default.
    var count: Int {
        styles.count
    }

    /// The stable id of `style`, adding it when it is new; `nil` when it is new and the table is full.
    mutating func id(for style: TerminalStyle) -> UInt32? {
        // One hash lookup for both a known and a new style (round B1 of brief T17): the `default:` subscript inserts
        // the next id when the style is new. Known ids are below `styles.count`, so getting that id back means new.
        let nextID = UInt32(styles.count)
        let id = Self.value(of: &ids[style, default: nextID])
        guard id == nextID else {
            return id
        }
        guard styles.count < maxCount else {
            ids[style] = nil
            return nil
        }
        styles.append(style)
        return id
    }

    /// The value behind an `inout` access (used to insert through the `default:` subscript and read the result).
    private static func value(of slot: inout UInt32) -> UInt32 {
        slot
    }

    /// The style of `id`; an id the table does not hold gives the default style.
    func style(for id: UInt32) -> TerminalStyle {
        Int(id) < styles.count ? styles[Int(id)] : .default
    }

    /// True when the table holds `id`.
    func contains(_ id: UInt32) -> Bool {
        Int(id) < styles.count
    }

    /// Keeps the default style and the styles whose id is marked in `used` (indexed by id), renumbered in id order.
    /// Returns the old-to-new id map (indexed by old id; unused ids map to 0). Compacts in place and keeps both
    /// buffers' capacity (round B3 of brief T17): the table fills up again after a compaction, and regrowing it from
    /// empty allocated and freed every intermediate size each time, which stayed in the process footprint.
    mutating func compact(keeping used: [Bool]) -> [UInt32] {
        var remap = [UInt32](repeating: TerminalCell.defaultStyleID, count: styles.count)
        // A kept style moves to a lower or equal id, so moving them in id order never overwrites one still to move.
        var keptCount = 1
        for id in 1 ..< styles.count where id < used.count && used[id] {
            remap[id] = UInt32(keptCount)
            styles[keptCount] = styles[id]
            keptCount += 1
        }
        styles.removeLast(styles.count - keptCount)
        ids.removeAll(keepingCapacity: true)
        for (id, style) in styles.enumerated() {
            ids[style] = UInt32(id)
        }
        return remap
    }
}
