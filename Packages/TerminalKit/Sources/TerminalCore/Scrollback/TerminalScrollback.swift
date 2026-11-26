import Foundation

/// The lines that scrolled off the top of the normal screen, oldest first (ADR 0031 D4, TE-SCR-09).
///
/// A ring buffer capped by lines (`lineCap`) and by bytes (`byteCap`, `TerminalScrollbackLine.byteEstimate`
/// summed over the lines held). Appending drops the oldest lines until both caps hold again; a line that alone is
/// over the byte cap is not kept. Appending and dropping never shift the other lines: the storage only grows,
/// doubling up to `lineCap` slots, and is rearranged only when it grows.
struct TerminalScrollback: Sendable {
    /// Slots the storage starts with once the first line arrives.
    private static let initialSlots = 64
    /// Growth factor of the storage.
    private static let growthFactor = 2

    private(set) var lineCap: Int
    let byteCap: Int
    /// Slots; the lines are `storage[(start + i) % storage.count]` for `i` in `0 ..< count`, others are empty lines.
    private var storage: ContiguousArray<TerminalScrollbackLine> = []
    private var start = 0
    private(set) var count = 0
    /// Sum of `byteEstimate` over the lines held.
    private(set) var byteCount = 0

    /// An empty scrollback holding at most `lineCap` lines and `byteCap` bytes (each clamped to at least 0). The
    /// caller clamps `lineCap` to the setting's range; tests may pass smaller caps.
    init(lineCap: Int, byteCap: Int) {
        self.lineCap = max(lineCap, 0)
        self.byteCap = max(byteCap, 0)
    }

    /// The line at `index`, 0 = oldest; must be in `0 ..< count`.
    func line(at index: Int) -> TerminalScrollbackLine {
        storage[(start + index) % storage.count]
    }

    /// Applies `change` to the shell marks of the line at `index` (G7 settles an agent turn there); must be in
    /// `0 ..< count`.
    mutating func updateShellMarks(at index: Int, _ change: (inout TerminalShellRowMarks) -> Void) {
        storage[(start + index) % storage.count].updateShellMarks(change)
    }

    /// Adds `line` as the newest, then drops the oldest lines until both caps hold.
    mutating func append(_ line: TerminalScrollbackLine) {
        guard lineCap > 0 else {
            return
        }
        if count == lineCap, count == storage.count {
            // Full: the new line takes the oldest line's slot directly (one write instead of an empty line first).
            byteCount += line.byteEstimate - storage[start].byteEstimate
            storage[start] = line
            start = (start + 1) % storage.count
            dropOverByteCap()
            return
        }
        if count == lineCap {
            removeOldest()
        }
        if count == storage.count {
            grow()
        }
        storage[(start + count) % storage.count] = line
        count += 1
        byteCount += line.byteEstimate
        dropOverByteCap()
    }

    private mutating func dropOverByteCap() {
        while byteCount > byteCap, count > 0 {
            removeOldest()
        }
    }

    /// Clears the soft-wrap and wrap-padding marks of the newest line, if any (brief T13 fix round 3). The byte count
    /// is re-summed for that line.
    mutating func clearNewestSoftWrap() {
        guard count > 0 else {
            return
        }
        let index = (start + count - 1) % storage.count
        guard storage[index].isSoftWrapped else {
            return
        }
        byteCount -= storage[index].byteEstimate
        storage[index].clearSoftWrap()
        byteCount += storage[index].byteEstimate
    }

    /// Sets the line cap (clamped to at least 0; a Settings change, brief KE-C item 3). A lower cap drops the oldest
    /// lines over it at once and shrinks the storage to the lines kept; a higher cap keeps every line and lets the
    /// storage grow up to it. Returns the number of lines dropped.
    @discardableResult
    mutating func setLineCap(_ cap: Int) -> Int {
        let cap = max(cap, 0)
        lineCap = cap
        let dropped = max(count - cap, 0)
        guard dropped > 0 || storage.count > cap else {
            return 0
        }
        for _ in 0 ..< dropped {
            removeOldest()
        }
        var kept = ContiguousArray<TerminalScrollbackLine>()
        kept.reserveCapacity(count)
        for index in 0 ..< count {
            kept.append(line(at: index))
        }
        storage = kept
        start = 0
        return dropped
    }

    /// Removes every line (ED 3, RIS) and frees the storage.
    mutating func removeAll() {
        storage = []
        start = 0
        count = 0
        byteCount = 0
    }

    private mutating func removeOldest() {
        byteCount -= storage[start].byteEstimate
        storage[start] = TerminalScrollbackLine()
        start = (start + 1) % storage.count
        count -= 1
    }

    /// Doubles the slots (at most `lineCap`), moving the lines to the front in order.
    private mutating func grow() {
        let slots = min(max(storage.count * Self.growthFactor, Self.initialSlots), lineCap)
        // Filled whole, then overwritten: `append(contentsOf: repeatElement(...))` walks a generic iterator per slot
        // in debug builds (G10a).
        var grown = ContiguousArray(repeating: TerminalScrollbackLine(), count: slots)
        var index = 0
        while index < count {
            grown[index] = line(at: index)
            index += 1
        }
        storage = grown
        start = 0
    }
}
