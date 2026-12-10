/// A least-recently-used set of keys bounded by the total cost of their values (CHATVIEW thumbnails: decoded pixel
/// bytes). Pure: it holds the values and says which keys it dropped, so the owner forgets them too.
struct ChatImageLRU<Key: Hashable & Sendable, Value: Sendable>: Sendable {
    let capacity: Int
    private var entries: [Key: (value: Value, cost: Int, stamp: Int)] = [:]
    private var clock = 0
    private(set) var totalCost = 0

    init(capacity: Int) {
        self.capacity = capacity
    }

    var count: Int {
        entries.count
    }

    /// The value for `key`, marking it as the most recently used.
    mutating func value(for key: Key) -> Value? {
        guard let entry = entries[key] else {
            return nil
        }
        clock += 1
        entries[key] = (entry.value, entry.cost, clock)
        return entry.value
    }

    /// Whether `key` is held, without marking it used.
    func contains(_ key: Key) -> Bool {
        entries[key] != nil
    }

    /// Stores `value` as the most recently used and drops the least recently used entries until the total cost fits;
    /// returns the dropped keys. A value costing more than the whole capacity is not kept (its key is returned).
    @discardableResult
    mutating func insert(_ value: Value, cost: Int, for key: Key) -> [Key] {
        remove(key)
        guard cost <= capacity else {
            return [key]
        }
        clock += 1
        entries[key] = (value, cost, clock)
        totalCost += cost
        var dropped: [Key] = []
        while totalCost > capacity, let oldest = entries.min(by: { $0.value.stamp < $1.value.stamp })?.key {
            remove(oldest)
            dropped.append(oldest)
        }
        return dropped
    }

    mutating func remove(_ key: Key) {
        if let old = entries.removeValue(forKey: key) {
            totalCost -= old.cost
        }
    }

    mutating func removeAll() {
        entries.removeAll()
        totalCost = 0
    }
}
