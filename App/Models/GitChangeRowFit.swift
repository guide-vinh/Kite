import CoreGraphics

/// What a Changes row gives up (brief 29B round 2 fix 1 F3): the file name is never squeezed while anything else on the
/// row can give way. The row actions always keep their room. The path truncates first; below its floor
/// (`Limits.changeRowPathMinimumCharacters`) it drops whole; then the "Submodule" tag drops; only then does the name
/// truncate. The full path stays in the tooltip; the path and the tag stay in the accessibility label. Pure.
struct GitChangeRowFit: Sendable, Equatable {
    /// The natural widths of the row's parts; `0`: the row has no such part.
    struct Widths: Sendable, Equatable {
        var name: CGFloat
        var path: CGFloat = 0
        /// The narrowest the path may get: `Limits.changeRowPathMinimumCharacters` of it, with the ellipsis.
        var pathFloor: CGFloat = 0
        var tag: CGFloat = 0
        var actions: CGFloat = 0
        /// Between the name and the path, and between the tag and the actions.
        var gap: CGFloat = 0
        /// The least room between the leading text and the trailing tag or actions.
        var trailingGap: CGFloat = 0
    }

    let name: CGFloat
    /// `0`: the path is dropped.
    let path: CGFloat
    /// `0`: the tag is dropped.
    let tag: CGFloat
    let actions: CGFloat
}

extension GitChangeRowFit {
    init(available: CGFloat, widths: Widths) {
        let room = available - Self.trailingRoom(tag: 0, widths: widths)
        let roomWithTag = available - Self.trailingRoom(tag: widths.tag, widths: widths)
        let pathRoom = roomWithTag - widths.name - widths.gap
        if widths.path > 0, pathRoom >= min(widths.pathFloor, widths.path) {
            let path = min(widths.path, pathRoom)
            self.init(name: widths.name, path: path, tag: widths.tag, actions: widths.actions)
        } else if roomWithTag >= widths.name {
            self.init(name: widths.name, path: 0, tag: widths.tag, actions: widths.actions)
        } else {
            self.init(name: max(0, min(widths.name, room)), path: 0, tag: 0, actions: widths.actions)
        }
    }

    /// What the tag and the actions take from the leading text.
    private static func trailingRoom(tag: CGFloat, widths: Widths) -> CGFloat {
        let parts = [tag, widths.actions].filter { $0 > 0 }
        guard !parts.isEmpty else {
            return 0
        }
        return parts.reduce(0, +) + CGFloat(parts.count - 1) * widths.gap + widths.trailingGap
    }
}
