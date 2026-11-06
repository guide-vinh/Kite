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
}
