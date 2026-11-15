import CoreGraphics

/// The Chrome rule for a tab strip (UX1-07, UX1-08): while the pointer is inside the strip, each slot keeps the width
/// it had when the pointer came in. A title that changes does not re-flow the strip (a longer one truncates in its
/// slot), and after a close the next tab moves into the closed tab's slot at the closed tab's width, so its close
/// button lands under the still pointer. Released when the pointer leaves; the strip then re-flows once. Slots, not
/// tabs, keep the widths: the strip's pixels stay put, only the tabs move through them. Pure.
struct TabStripWidthFreeze<ID: Hashable & Sendable>: Sendable, Equatable {
    /// The frozen width of each slot, in strip order; `nil`: not frozen (natural widths).
    private(set) var slots: [CGFloat]?
    /// Each tab's width as last laid out.
    private var measured: [ID: CGFloat] = [:]

    var isFrozen: Bool {
        slots != nil
    }

    /// A tab was laid out `width` wide.
    mutating func measured(_ width: CGFloat, for id: ID) {
        if measured[id] != width {
            measured[id] = width
        }
    }

    /// The pointer came into the strip showing `order`: keep each tab's width in its slot. Nothing is kept while a tab
    /// is not measured yet, and a strip already frozen keeps the widths it had.
    mutating func pointerEntered(order: [ID]) {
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
