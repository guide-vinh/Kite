/// A bounded key/value cache that evicts the least recently used entry once `capacity` is reached. Pure value type.
struct LRUCache<Key: Hashable, Value> {
    private struct Entry {
        var value: Value
        var lastUse: UInt64
    }

    let capacity: Int
    private var entries: [Key: Entry] = [:]
    private var clock: UInt64 = 0

    /// - Parameter capacity: the most entries kept (at least 1).
    init(capacity: Int) {
        self.capacity = max(1, capacity)
    }

    var count: Int {
        entries.count
    }

    /// The value for `key` without changing its recency (safe to call while rendering).
    func peek(_ key: Key) -> Value? {
        entries[key]?.value
    }

    /// The value for `key`, marking it as the most recently used.
    mutating func value(for key: Key) -> Value? {
        guard var entry = entries[key] else {
            return nil
        }
        clock += 1
        entry.lastUse = clock
        entries[key] = entry
        return entry.value
    }

    /// Stores `value` for `key` as the most recently used entry, evicting the least recently used one when full.
    mutating func insert(_ value: Value, for key: Key) {
        clock += 1
        if entries[key] == nil, entries.count >= capacity, let oldest = leastRecentlyUsedKey() {
            entries[oldest] = nil
        }
        entries[key] = Entry(value: value, lastUse: clock)
    }

    private func leastRecentlyUsedKey() -> Key? {
        entries.min { $0.value.lastUse < $1.value.lastUse }?.key
    }
}
