/// The ⌥⌘1…9 "Go to Project N" slots over the rail order: 1…8 are positions, 9 is always the last project (as
/// Safari's ⌘9).
enum ProjectShortcutSlot {
    /// The slots, in menu order.
    static let all = Array(1 ... 9)
    /// The slot that always means the last project.
    static let last = 9

    /// The index in `count` rail items that slot `slot` goes to; `nil` when there is no such project.
    static func index(forSlot slot: Int, count: Int) -> Int? {
        guard count > 0, all.contains(slot) else {
            return nil
        }
        if slot == last {
            return count - 1
        }
        return slot <= count ? slot - 1 : nil
    }

    /// The slot that reaches the item at `index` of `count` (shown as its key caps); `nil` past position 8 unless it is
    /// the last item.
    static func slot(forIndex index: Int, count: Int) -> Int? {
        guard index >= 0, index < count else {
            return nil
        }
        if index < last - 1 {
            return index + 1
        }
        return index == count - 1 ? last : nil
    }
}
