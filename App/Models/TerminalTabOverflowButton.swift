/// One overflow button of the overflowing terminal strip (brief 43 Peer 5 item 9): the pills it lists, by the side of
/// the viewport they are hidden on, in strip order. Its chevron points where they are: "«N" for pills hidden before
/// (left of) the viewport, "»N" after it, "‹L›R" when one button stands for both sides (`TerminalTabStripOverflow
/// .overflowButtons(firstIndex:)`: when there is no room for a second button). Pure.
struct TerminalTabOverflowButton: Equatable {
    /// Where the listed pills are hidden.
    enum Direction: Equatable {
        case leading
        case trailing
        case both
    }

    /// The hidden pills before the viewport (indices into the strip's tabs).
    let leading: [Int]
    /// The hidden pills after the viewport.
    let trailing: [Int]

    /// `nil` when neither side lists a pill (no button).
    init?(leading: [Int], trailing: [Int]) {
        guard !leading.isEmpty || !trailing.isEmpty else {
            return nil
        }
        self.leading = leading
        self.trailing = trailing
    }

    var direction: Direction {
        if leading.isEmpty {
            return .trailing
        }
        return trailing.isEmpty ? .leading : .both
    }

    /// Every listed pill, in strip order (the menu's items; the left ones first).
    var indices: [Int] {
        leading + trailing
    }
}
