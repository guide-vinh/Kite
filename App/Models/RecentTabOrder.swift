/// The order of Recent Files (⌘E in JetBrains): the open editor tabs, most recently activated first, except that the
/// active tab comes second, so the first row is the previous tab and ⌘E ↩ switches back (as in IntelliJ). Pure.
enum RecentTabOrder {
    /// `activation` with `id` moved to the front (most recent first).
    static func noting<ID: Equatable>(_ id: ID, in activation: [ID]) -> [ID] {
        [id] + activation.filter { $0 != id }
    }

    /// The open tabs (`strip`, in strip order) for Recent Files: those in `activation` in that order (closed ones
    /// skipped), then tabs never activated in strip order; when the first is the `active` tab it swaps with the second.
    static func recentFiles<ID: Equatable>(activation: [ID], strip: [ID], active: ID?) -> [ID] {
        var order = activation.filter(strip.contains)
        order += strip.filter { !order.contains($0) }
        if order.count > 1, let active, order.first == active {
            order.swapAt(0, 1)
        }
        return order
    }
}
