import CoreGraphics

/// When a row or tab shows a native tooltip (UX1-15, Supervisor decision): only when its text is truncated on screen,
/// or when the tooltip says something the screen does not (a full path, a session title the pill shortens). A tooltip
/// that only repeats text shown in full is dropped: it popped over the next rows while scanning a list. Icon-only
/// buttons keep theirs and do not ask. Pure.
enum HoverTooltip {
    /// The tooltip to give, or `nil` for none.
    /// - Parameters:
    ///   - tooltip: the full text the tooltip would show.
    ///   - addsInformation: the tooltip holds something not on screen even when nothing is truncated.
    ///   - isTruncated: the text on screen is cut (an ellipsis) or a part of it gave way.
    static func text(_ tooltip: String, addsInformation: Bool, isTruncated: Bool) -> String? {
        guard !tooltip.isEmpty, addsInformation || isTruncated else {
            return nil
        }
        return tooltip
    }

    /// The tooltip when the screen shows `shown`: it adds information unless it is that same text.
    static func text(_ tooltip: String, shown: String, isTruncated: Bool) -> String? {
        text(tooltip, addsInformation: tooltip != shown, isTruncated: isTruncated)
    }

    /// A text laid out `shown` wide is truncated when it needs more than that (`ideal`, its width on one line without
    /// a limit). Unmeasured (`nil`) counts as whole, so nothing shows before the first layout.
    static func isTruncated(ideal: CGFloat?, shown: CGFloat?) -> Bool {
        guard let ideal, let shown else {
            return false
        }
        return ideal > shown + Layout.measureTolerance
    }
}
