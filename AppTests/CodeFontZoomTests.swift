@testable import Kite
import Testing

/// View > Bigger / Smaller / Actual Size for the editor and terminal sizes: one whole-point step for both, clamped at
/// the limits by a partial step that keeps their difference, disabled at a limit; Actual Size gives each its default.
struct CodeFontZoomTests {
    private static let min = Limits.minCodeFontSize
    private static let max = Limits.maxCodeFontSize
    private static let step = Limits.codeFontZoomStep

    private static func sizes(_ editor: Double, _ terminal: Double) -> CodeFontSizes {
        CodeFontSizes(editor: editor, terminal: terminal)
    }

    @Test func limitsAndStepAreTheChosenValues() {
        #expect(Self.min == 8)
        #expect(Self.max == 36)
        #expect(Self.step == 1)
        #expect(Layout.editorDefaultFontSize == Layout.terminalDefaultFontSize)
    }

    /// (before, after Bigger)
    @Test(arguments: [
        (sizes(12.5, 12.5), sizes(13.5, 13.5)), // a whole step for both
        (sizes(14, 12), sizes(15, 13)), // the difference is kept
        (sizes(35.5, 30), sizes(36, 30.5)), // partial step: the larger lands on the max, the difference is kept
        (sizes(20, 35.75), sizes(20.25, 36)), // partial step decided by the terminal
        (sizes(36, 20), sizes(36, 20)), // either at the max: unchanged
        (sizes(20, 36), sizes(20, 36)),
    ])
    func bigger(before: CodeFontSizes, expected: CodeFontSizes) {
        #expect(CodeFontZoom.bigger(before) == expected)
        #expect(expected.editor - expected.terminal == before.editor - before.terminal)
    }

    /// (before, after Smaller)
    @Test(arguments: [
        (sizes(12.5, 12.5), sizes(11.5, 11.5)),
        (sizes(14, 12), sizes(13, 11)),
        (sizes(8.5, 12), sizes(8, 11.5)), // partial step: the smaller lands on the min
        (sizes(20, 8.25), sizes(19.75, 8)),
        (sizes(8, 20), sizes(8, 20)), // either at the min: unchanged
        (sizes(20, 8), sizes(20, 8)),
    ])
    func smaller(before: CodeFontSizes, expected: CodeFontSizes) {
        #expect(CodeFontZoom.smaller(before) == expected)
        #expect(expected.editor - expected.terminal == before.editor - before.terminal)
    }

    @Test func actualSizeIsEachDefault() {
        #expect(CodeFontZoom.actualSize() == Self.sizes(Layout.editorDefaultFontSize, Layout.terminalDefaultFontSize))
    }

    /// (sizes, can make bigger, can make smaller, is actual size)
    @Test(arguments: [
        (sizes(12.5, 12.5), true, true, true), // the defaults
        (sizes(13.5, 12.5), true, true, false),
        (sizes(36, 36), false, true, false), // both at the max
        (sizes(36, 20), false, true, false), // one at the max
        (sizes(20, 36), false, true, false),
        (sizes(8, 8), true, false, false), // both at the min
        (sizes(8, 20), true, false, false), // one at the min
        (sizes(35.5, 8.5), true, true, false), // near both limits: partial steps remain
    ])
    func enablement(sizes: CodeFontSizes, canBigger: Bool, canSmaller: Bool, isActual: Bool) {
        #expect(CodeFontZoom.canMakeBigger(sizes) == canBigger)
        #expect(CodeFontZoom.canMakeSmaller(sizes) == canSmaller)
        #expect(CodeFontZoom.isActualSize(sizes) == isActual)
    }

    /// Pressing Bigger until it is disabled ends exactly at the max (never past it), whatever the start.
    @Test(arguments: [sizes(12.5, 12.5), sizes(8, 8), sizes(10.25, 15)])
    func biggerRepeatedlyStopsAtTheMax(start: CodeFontSizes) {
        var current = start
        while CodeFontZoom.canMakeBigger(current) {
            current = CodeFontZoom.bigger(current)
        }
        #expect(Swift.max(current.editor, current.terminal) == Self.max)
        #expect(current.editor - current.terminal == start.editor - start.terminal)
    }
}
