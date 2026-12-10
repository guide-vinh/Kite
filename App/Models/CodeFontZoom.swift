/// View > Bigger / Smaller / Actual Size for the code fonts (pure), for a `CodeFontZoomTarget` (the key window's
/// focus).
///
/// Only the target's sizes move; the other size is never touched. With both targeted, Bigger and Smaller move the
/// editor and terminal sizes by the same amount, so a difference between them is kept exactly: the amount is
/// `Limits.codeFontZoomStep`, or less when a whole step would take a targeted size past its limit (a partial step that
/// lands the nearer one on the limit). Once a targeted size is at the limit the item is disabled. Actual Size returns
/// each targeted size to its own default.
enum CodeFontZoom {
    /// The targeted sizes one step (or the partial step to the max) larger; unchanged when one is at the max.
    static func bigger(_ sizes: CodeFontSizes, target: CodeFontZoomTarget = .both) -> CodeFontSizes {
        moved(sizes, by: biggerDelta(sizes, target: target), target: target)
    }

    /// The targeted sizes one step (or the partial step to the min) smaller; unchanged when one is at the min.
    static func smaller(_ sizes: CodeFontSizes, target: CodeFontZoomTarget = .both) -> CodeFontSizes {
        moved(sizes, by: -smallerDelta(sizes, target: target), target: target)
    }

    /// Each size's own default.
    static func actualSize() -> CodeFontSizes {
        CodeFontSizes(editor: Layout.editorDefaultFontSize, terminal: Layout.terminalDefaultFontSize)
    }

    /// The targeted sizes back to their own defaults; the other size unchanged.
    static func actualSize(_ sizes: CodeFontSizes, target: CodeFontZoomTarget) -> CodeFontSizes {
        let defaults = actualSize()
        return CodeFontSizes(
            editor: target.includesEditor ? defaults.editor : sizes.editor,
            terminal: target.includesTerminal ? defaults.terminal : sizes.terminal
        )
    }

    /// Bigger is enabled: no targeted size is at the max.
    static func canMakeBigger(_ sizes: CodeFontSizes, target: CodeFontZoomTarget = .both) -> Bool {
        biggerDelta(sizes, target: target) > 0
    }

    /// Smaller is enabled: no targeted size is at the min.
    static func canMakeSmaller(_ sizes: CodeFontSizes, target: CodeFontZoomTarget = .both) -> Bool {
        smallerDelta(sizes, target: target) > 0
    }

    /// The targeted sizes are their defaults (Actual Size is disabled then).
    static func isActualSize(_ sizes: CodeFontSizes, target: CodeFontZoomTarget = .both) -> Bool {
        actualSize(sizes, target: target) == sizes
    }

    // MARK: Private

    /// How far the targeted sizes can grow: a step, or the room the nearer one has left below the max (never
    /// negative).
    private static func biggerDelta(_ sizes: CodeFontSizes, target: CodeFontZoomTarget) -> Double {
        let room = targeted(sizes, target).map { Limits.maxCodeFontSize - $0 }.min() ?? 0
        return max(0, min(Limits.codeFontZoomStep, room))
    }

    /// How far the targeted sizes can shrink: a step, or the room the nearer one has left above the min (never
    /// negative).
    private static func smallerDelta(_ sizes: CodeFontSizes, target: CodeFontZoomTarget) -> Double {
        let room = targeted(sizes, target).map { $0 - Limits.minCodeFontSize }.min() ?? 0
        return max(0, min(Limits.codeFontZoomStep, room))
    }

    /// The sizes `target` changes.
    private static func targeted(_ sizes: CodeFontSizes, _ target: CodeFontZoomTarget) -> [Double] {
        (target.includesEditor ? [sizes.editor] : []) + (target.includesTerminal ? [sizes.terminal] : [])
    }

    private static func moved(_ sizes: CodeFontSizes, by delta: Double, target: CodeFontZoomTarget) -> CodeFontSizes {
        CodeFontSizes(
            editor: sizes.editor + (target.includesEditor ? delta : 0),
            terminal: sizes.terminal + (target.includesTerminal ? delta : 0)
        )
    }
}
