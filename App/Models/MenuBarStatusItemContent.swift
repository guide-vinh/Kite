/// What the menu bar's status item shows: the icon and, beside it, the account usage (`MenuBarStatusItemImage`).
struct MenuBarStatusItemContent: Sendable, Equatable {
    struct Segment: Sendable, Equatable {
        let text: String
        let isBold: Bool
    }

    let image: ImageAssetName
    /// The usage, drawn one after the other; empty: the icon alone.
    let segments: [Segment]
    /// While a session needs the user the usage steps back, so the bell leads.
    let isDimmed: Bool
    let accessibilityLabel: String

    init(
        state: MenuBarIconState, numbers: [MenuBarUsageNumber], accessibilityLabel: String, text: MenuBarUsageText
    ) {
        image = ImageAssetName(menuBar: state)
        isDimmed = state == .attention
        self.accessibilityLabel = accessibilityLabel
        var segments: [Segment] = []
        for number in numbers {
            if !segments.isEmpty {
                segments.append(Segment(text: text.statusSeparator, isBold: false))
            }
            segments.append(Segment(text: text.status(number), isBold: number.isNearLimit && state != .attention))
        }
        self.segments = segments
    }
}
