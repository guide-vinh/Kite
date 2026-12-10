import CoreGraphics

/// The Chrome rule for a tab strip (UX1-07, UX1-08): while the pointer is inside the strip, each slot keeps the width
/// it had when the pointer came in. A title that changes does not re-flow the strip (a longer one truncates in its
/// slot), and after a close the next tab moves into the closed tab's slot at the closed tab's width, so its close
/// button lands under the still pointer. Released when the pointer leaves; the strip then re-flows once. Slots, not
/// tabs, keep the widths: the strip's pixels stay put, only the tabs move through them. A rename is the user's own
/// change, not a program's: it re-flows the strip so the tab shows its new name, and the strip freezes again at the
/// widths it then lays out (`renamed(_:order:)`, t05 T25: "kitetabone" read "ki…" in the old "zsh" slot). Pure.
struct TabStripWidthFreeze<ID: Hashable & Sendable>: Sendable, Equatable {
    /// The frozen width of each slot, in strip order; `nil`: not frozen (natural widths).
    private(set) var slots: [CGFloat]?
    /// Each tab's width as last laid out.
    private var measured: [ID: CGFloat] = [:]
    /// The renamed tab the strip waits for (`renamed(_:order:)`): once it is laid out at a new width, the strip
    /// freezes again in `refreezeOrder`.
    private var renamedID: ID?
    private var refreezeOrder: [ID] = []

    var isFrozen: Bool {
        slots != nil
    }

    /// A tab was laid out `width` wide. The renamed tab the strip waits for, at its new width: frozen again.
    mutating func measured(_ width: CGFloat, for id: ID) {
        guard measured[id] != width else {
            return
        }
        measured[id] = width
        if renamedID == id {
            pointerEntered(order: refreezeOrder)
        }
    }

    /// The pointer came into the strip showing `order`: keep each tab's width in its slot. Nothing is kept while a tab
    /// is not measured yet, and a strip already frozen keeps the widths it had.
    mutating func pointerEntered(order: [ID]) {
        renamedID = nil
        guard slots == nil else {
            return
        }
        let open = Set(order)
        measured = measured.filter { open.contains($0.key) } // Forget closed tabs.
        let widths = order.compactMap { measured[$0] }
        slots = widths.count == order.count && !widths.isEmpty ? widths : nil
    }

    /// The pointer left the strip: natural widths again.
    mutating func pointerExited() {
        slots = nil
        renamedID = nil
    }

    /// Tab `id` of the strip showing `order` was renamed while frozen: natural widths, so its slot takes the width of
    /// its new name; frozen again once that tab is laid out at a new width (a name as wide as the old one keeps the
    /// strip unfrozen until the pointer leaves). Nothing while not frozen.
    mutating func renamed(_ id: ID, order: [ID]) {
        guard slots != nil else {
            return
        }
        slots = nil
        renamedID = id
        refreezeOrder = order
    }

    /// The width of each of `count` tabs; `nil` for the whole strip while it is not frozen, or when the frozen widths
    /// no longer fit `room` (the strip got narrower). A tab opened while frozen, past the frozen slots, takes its
    /// natural width (`nil` in its place), reckoned here at `minimumWidth`.
    /// - Parameters:
    ///   - room: the width for the tabs and the gaps between them.
    ///   - spacing: the gap between two tabs.
    func widths(count: Int, room: CGFloat, spacing: CGFloat, minimumWidth: CGFloat) -> [CGFloat?]? {
        guard let slots, count > 0 else {
            return nil
        }
        let widths: [CGFloat?] = (0 ..< count).map { $0 < slots.count ? slots[$0] : nil }
        let total = widths.reduce(0) { $0 + ($1 ?? minimumWidth) } + spacing * CGFloat(count - 1)
        return total <= room + Layout.measureTolerance ? widths : nil
    }
}
