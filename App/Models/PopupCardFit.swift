import CoreGraphics

/// How tall a card's scrolling list may be, from what the card measured: everything but the list keeps its real height,
/// wrapped text included, and the list takes the room that leaves. Pure.
struct PopupCardFit: Sendable, Equatable {
    /// The height of the content the list is part of.
    var content: CGFloat = 0
    /// The height of the list as shown.
    var list: CGFloat = 0

    private var besideList: CGFloat {
        max(0, content - list)
    }

    /// The list's most, in a card whose content has `room` (`PopupGeometry.room`), and never more than `budget`.
    func listMaxHeight(room: CGFloat, budget: CGFloat = .infinity) -> CGFloat {
        max(0, min(budget, room - besideList))
    }
}
