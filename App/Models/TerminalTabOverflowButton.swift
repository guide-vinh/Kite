/// One overflow button of the overflowing terminal strip (brief 43 Peer 5 item 9): the pills it lists, by the side of
/// the viewport they are hidden on, in strip order. Its label: "«N" when every listed pill is hidden before (left of)
/// the viewport, otherwise "»N" with N all the pills it lists, also when one button stands for both sides
/// (`TerminalTabStripOverflow.overflowButtons(firstIndex:)`: when there is no room for a second button; brief 43
/// Peer 8: one number, so the label fits its slot). Its menu and VoiceOver label still tell the two sides apart. Pure.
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

    /// The number the label shows: every listed pill.
    var shownCount: Int {
        leading.count + trailing.count
    }

    /// `true` when the label's chevron points left ("«N"): every listed pill is hidden on the left.
    var pointsLeading: Bool {
        direction == .leading
    }
}
