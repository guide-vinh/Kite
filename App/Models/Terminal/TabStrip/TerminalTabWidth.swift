import CoreGraphics

/// The widest a terminal tab may be. Tabs take their natural width (title plus insets), left-aligned, up to
/// `maximum`; when the strip runs out of space they shrink equally to `available / count`, never below `minimum`
/// (beyond that the strip scrolls). The default bounds are the Medium text size's; the strip passes its scaled ones.
enum TerminalTabWidth {
    static func maximumWidth(
        available: CGFloat,
        count: Int,
        minimum: CGFloat = Layout.terminalTabMinWidth.base,
        maximum: CGFloat = Layout.terminalTabMaxWidth.base
    ) -> CGFloat {
        guard count > 0, available > 0 else {
            return maximum
        }
        return max(minimum, min(maximum, available / CGFloat(count)))
    }

    /// The widest a pill may be when the pills fit their titles (step 50 W5): pills whose natural width (floored at
    /// `floor`) is below the cap keep it, and the longer ones share what is left equally, so a short title never
    /// gives up room to a long one. Kept within `minimum ... maximum`. With every natural width at least `maximum`
    /// this is `maximumWidth(available:count:minimum:maximum:)`.
    /// - Parameter available: the width for the pills (the gaps already taken out).
    static func cap(
        naturalWidths: [CGFloat],
        available: CGFloat,
        floor: CGFloat,
        minimum: CGFloat,
        maximum: CGFloat
    ) -> CGFloat {
        let sorted = naturalWidths.map { max(floor, $0) }.sorted()
        var fixed: CGFloat = 0
        for (index, natural) in sorted.enumerated() {
            let share = (available - fixed) / CGFloat(sorted.count - index)
            if share <= natural {
                return max(minimum, min(maximum, share))
            }
            fixed += natural
        }
        return maximum
    }
}
