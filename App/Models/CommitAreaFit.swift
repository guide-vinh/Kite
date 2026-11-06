import CoreGraphics

/// What the commit area may take of its panel, from what it measured: every part keeps its real height, and the field
/// and the failure output take what that leaves, so the list keeps its rows and nothing leaves the window. Pure.
struct CommitAreaFit: Sendable, Equatable {
    /// The whole area, as shown.
    var content: CGFloat = 0
    /// The message field, as shown.
    var field: CGFloat = 0
    /// The failure output's box, as shown.
    var output: CGFloat = 0

    /// The field's most, within `room`: `limit` at best, never under `minimum`.
    func fieldMaxHeight(room: CGFloat, minimum: CGFloat, limit: CGFloat) -> CGFloat {
        max(minimum, min(limit, room - max(0, content - field)))
    }

    /// The output's most, within `room`: `limit` at best, never under `minimum`.
    func outputMaxHeight(room: CGFloat, minimum: CGFloat, limit: CGFloat) -> CGFloat {
        max(minimum, PopupCardFit(content: content, list: output).listMaxHeight(room: room, budget: limit))
    }
}
