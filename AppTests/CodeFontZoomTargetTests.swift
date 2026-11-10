@testable import Kite
import Testing

/// View > Bigger / Smaller / Actual Size follow the key window's focus (brief 42 B): the focus picks the target, and
/// each item changes only the target's size(s), enabled per target at the min, the max and the defaults.
struct CodeFontZoomTargetTests {
    private static let max = Limits.maxCodeFontSize

    private static func sizes(_ editor: Double, _ terminal: Double) -> CodeFontSizes {
        CodeFontSizes(editor: editor, terminal: terminal)
    }

    /// (terminal focused, editor focused, target)
    @Test(arguments: [
        (true, false, CodeFontZoomTarget.terminal),
        (false, true, .editor),
        (false, false, .both), // Files, Changes, a popup, no project window
        (true, true, .terminal), // a stale editor report never takes the terminal's keys
    ])
    func focusPicksTheTarget(terminalFocused: Bool, editorFocused: Bool, expected: CodeFontZoomTarget) {
        #expect(CodeFontZoomTarget.forFocus(terminalFocused: terminalFocused, editorFocused: editorFocused) == expected)
    }

    /// (target, before, after Bigger, after Smaller)
    @Test(arguments: [
        (CodeFontZoomTarget.terminal, sizes(12.5, 12.5), sizes(12.5, 13.5), sizes(12.5, 11.5)),
        (.editor, sizes(12.5, 12.5), sizes(13.5, 12.5), sizes(11.5, 12.5)),
        (.both, sizes(12.5, 12.5), sizes(13.5, 13.5), sizes(11.5, 11.5)),
        // The untargeted size at a limit does not block the targeted one.
        (.terminal, sizes(36, 20), sizes(36, 21), sizes(36, 19)),
        (.editor, sizes(20, 8), sizes(21, 8), sizes(19, 8)),
        // Partial steps land the targeted size on the limit.
        (.terminal, sizes(12, 35.5), sizes(12, 36), sizes(12, 34.5)),
        (.editor, sizes(8.5, 30), sizes(9.5, 30), sizes(8, 30)),
    ])
    func biggerAndSmallerChangeOnlyTheTarget(
        target: CodeFontZoomTarget, before: CodeFontSizes, bigger: CodeFontSizes, smaller: CodeFontSizes
    ) {
        #expect(CodeFontZoom.bigger(before, target: target) == bigger)
        #expect(CodeFontZoom.smaller(before, target: target) == smaller)
    }

    /// (target, before, after Actual Size)
    @Test(arguments: [
        (CodeFontZoomTarget.terminal, sizes(20, 30), sizes(20, Layout.terminalDefaultFontSize)),
        (.editor, sizes(20, 30), sizes(Layout.editorDefaultFontSize, 30)),
        (.both, sizes(20, 30), CodeFontZoom.actualSize()),
    ])
    func actualSizeResetsOnlyTheTarget(target: CodeFontZoomTarget, before: CodeFontSizes, expected: CodeFontSizes) {
        #expect(CodeFontZoom.actualSize(before, target: target) == expected)
    }

    /// (target, sizes, can make bigger, can make smaller, is actual size)
    @Test(arguments: [
        (CodeFontZoomTarget.terminal, sizes(36, 36), false, true, false),
        (.terminal, sizes(36, 20), true, true, false), // the editor at the max does not matter
        (.terminal, sizes(8, 8), true, false, false),
        (.terminal, sizes(8, 20), true, true, false),
        (.terminal, sizes(30, Layout.terminalDefaultFontSize), true, true, true), // the editor zoomed: still actual
        (.editor, sizes(36, 20), false, true, false),
        (.editor, sizes(20, 36), true, true, false),
        (.editor, sizes(8, 20), true, false, false),
        (.editor, sizes(Layout.editorDefaultFontSize, 30), true, true, true),
        (.both, sizes(36, 20), false, true, false),
        (.both, sizes(20, 8), true, false, false),
        (.both, sizes(Layout.editorDefaultFontSize, 30), true, true, false),
        (.both, CodeFontZoom.actualSize(), true, true, true),
    ])
    func enablementPerTarget(
        target: CodeFontZoomTarget, sizes: CodeFontSizes, canBigger: Bool, canSmaller: Bool, isActual: Bool
    ) {
        #expect(CodeFontZoom.canMakeBigger(sizes, target: target) == canBigger)
        #expect(CodeFontZoom.canMakeSmaller(sizes, target: target) == canSmaller)
        #expect(CodeFontZoom.isActualSize(sizes, target: target) == isActual)
    }

    /// Pressing Bigger for one target until it is disabled ends with that size exactly at the max and the other
    /// untouched.
    @Test(arguments: [CodeFontZoomTarget.terminal, .editor])
    func biggerRepeatedlyMovesOnlyTheTarget(target: CodeFontZoomTarget) {
        let start = Self.sizes(10.25, 15)
        var current = start
        while CodeFontZoom.canMakeBigger(current, target: target) {
            current = CodeFontZoom.bigger(current, target: target)
        }
        #expect(current.terminal == (target == .terminal ? Self.max : start.terminal))
        #expect(current.editor == (target == .editor ? Self.max : start.editor))
    }
}
