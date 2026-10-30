/// Keeps the best `capacity` items seen so far, best first, by binary insertion (no full sort of all candidates).
struct TopMatches<Item> {
    private let capacity: Int
    private let isBetter: (Item, Item) -> Bool
    private(set) var items: [Item] = []

    /// - Parameter isBetter: a strict total order, `true` when the first item ranks before the second.
    init(capacity: Int, isBetter: @escaping (Item, Item) -> Bool) {
        self.capacity = capacity
        self.isBetter = isBetter
        items.reserveCapacity(capacity)
    }

    var isFull: Bool {
        items.count == capacity
    }

    mutating func insert(_ item: Item) {
        guard capacity > 0 else { return }
        if items.count == capacity {
            guard let worst = items.last, isBetter(item, worst) else { return }
            items.removeLast()
        }
        var low = 0
        var high = items.count
        while low < high {
            let middle = (low + high) / 2
            if isBetter(items[middle], item) {
                low = middle + 1
            } else {
                high = middle
            }
        }
        items.insert(item, at: low)
    }
}
