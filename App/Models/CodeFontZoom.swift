/// View > Bigger / Smaller / Actual Size for the code fonts (pure).
///
/// Bigger and Smaller move the editor and terminal sizes by the same amount, so a difference between them is kept
/// exactly: the amount is `Limits.codeFontZoomStep`, or less when a whole step would take either size past its limit
/// (a partial step that lands the nearer one on the limit). Once either size is at the limit the item is disabled.
/// Actual Size returns each size to its own default.
enum CodeFontZoom {
    /// Both sizes one step (or the partial step to the max) larger; unchanged when either is at the max.
    static func bigger(_ sizes: CodeFontSizes) -> CodeFontSizes {
        moved(sizes, by: biggerDelta(sizes))
    }

    /// Both sizes one step (or the partial step to the min) smaller; unchanged when either is at the min.
    static func smaller(_ sizes: CodeFontSizes) -> CodeFontSizes {
        moved(sizes, by: -smallerDelta(sizes))
    }

    /// Each size's own default.
    static func actualSize() -> CodeFontSizes {
        CodeFontSizes(editor: Layout.editorDefaultFontSize, terminal: Layout.terminalDefaultFontSize)
    }

    /// Bigger is enabled: neither size is at the max.
    static func canMakeBigger(_ sizes: CodeFontSizes) -> Bool {
        biggerDelta(sizes) > 0
    }

    /// Smaller is enabled: neither size is at the min.
    static func canMakeSmaller(_ sizes: CodeFontSizes) -> Bool {
        smallerDelta(sizes) > 0
    }

    /// Both sizes are their defaults (Actual Size is disabled then).
    static func isActualSize(_ sizes: CodeFontSizes) -> Bool {
        sizes == actualSize()
    }

    // MARK: Private

    /// How far both sizes can grow: a step, or the room the nearer size has left below the max (never negative).
    private static func biggerDelta(_ sizes: CodeFontSizes) -> Double {
        let room = min(Limits.maxCodeFontSize - sizes.editor, Limits.maxCodeFontSize - sizes.terminal)
        return max(0, min(Limits.codeFontZoomStep, room))
    }

    /// How far both sizes can shrink: a step, or the room the nearer size has left above the min (never negative).
    private static func smallerDelta(_ sizes: CodeFontSizes) -> Double {
        let room = min(sizes.editor - Limits.minCodeFontSize, sizes.terminal - Limits.minCodeFontSize)
        return max(0, min(Limits.codeFontZoomStep, room))
    }

    private static func moved(_ sizes: CodeFontSizes, by delta: Double) -> CodeFontSizes {
        CodeFontSizes(editor: sizes.editor + delta, terminal: sizes.terminal + delta)
    }
}
