import Foundation

/// One caret or selection of a multi-caret editor (`CaretSet`): `anchor` is where it started, `head` where it ends
/// and moves (⇧-arrows move the head). Offsets are UTF-16 units of the text storage. Equal offsets are an empty caret.
public struct Caret: Equatable, Hashable, Sendable {
    public var anchor: Int
    public var head: Int

    public init(anchor: Int, head: Int) {
        self.anchor = anchor
        self.head = head
    }

    /// An empty caret at `offset`.
    public init(at offset: Int) {
        self.init(anchor: offset, head: offset)
    }

    /// A selection of `range`, its head at the end.
    public init(range: NSRange) {
        self.init(anchor: range.location, head: NSMaxRange(range))
    }

    /// The selected range (empty for a caret).
    public var range: NSRange {
        NSRange(location: start, length: end - start)
    }

    public var start: Int {
        min(anchor, head)
    }

    public var end: Int {
        max(anchor, head)
    }

    public var isEmpty: Bool {
        anchor == head
    }

    /// Both offsets clamped to a text of `length` units.
    func clamped(toLength length: Int) -> Caret {
        Caret(anchor: min(max(anchor, 0), length), head: min(max(head, 0), length))
    }
}
