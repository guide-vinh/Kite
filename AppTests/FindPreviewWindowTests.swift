import AppKit
@testable import Kite
import Testing

/// Which whole lines the Find in Files preview shows for its height.
struct FindPreviewWindowTests {
    @Test func countsOnlyWholeLinesInsideTheInsets() {
        // 200 - 2 × 6 = 188 points: 11 lines of 16 (176), 12 would need 192.
        #expect(FindPreviewWindow.lineCount(height: 200, lineHeight: 16, inset: 6) == 11)
        #expect(FindPreviewWindow.lineCount(height: 204, lineHeight: 16, inset: 6) == 12)
        #expect(FindPreviewWindow.lineCount(height: 203.9, lineHeight: 16, inset: 6) == 11)
    }

    @Test func showsAtLeastTheMatchLine() {
        #expect(FindPreviewWindow.lineCount(height: 10, lineHeight: 16, inset: 6) == 1)
        #expect(FindPreviewWindow.lineCount(height: 0, lineHeight: 16, inset: 6) == 1)
        #expect(FindPreviewWindow.lineCount(height: 100, lineHeight: 0, inset: 6) == 1)
    }

    @Test func centresTheMatchLine() {
        #expect(FindPreviewWindow.visibleLines(matchLine: 20, available: 1 ... 60, count: 7) == 17 ... 23)
        // Even: the extra line goes below.
        #expect(FindPreviewWindow.visibleLines(matchLine: 20, available: 1 ... 60, count: 8) == 17 ... 24)
        #expect(FindPreviewWindow.visibleLines(matchLine: 20, available: 1 ... 60, count: 1) == 20 ... 20)
    }

    @Test func pinsToTheFileStartAndEnd() {
        #expect(FindPreviewWindow.visibleLines(matchLine: 2, available: 1 ... 60, count: 9) == 1 ... 9)
        #expect(FindPreviewWindow.visibleLines(matchLine: 59, available: 1 ... 60, count: 9) == 52 ... 60)
        #expect(FindPreviewWindow.visibleLines(matchLine: 1, available: 1 ... 60, count: 9) == 1 ... 9)
    }

    @Test func showsTheWholeExcerptWhenThePaneIsTallerThanIt() {
        #expect(FindPreviewWindow.visibleLines(matchLine: 9, available: 1 ... 13, count: 30) == 1 ... 13)
        // The excerpt is bounded (Limits.findPreviewMaxContextLines): never more than it.
        let maximum = Limits.findPreviewMaxContextLines
        let excerpt = 100 - maximum ... 100 + maximum
        #expect(FindPreviewWindow.visibleLines(matchLine: 100, available: excerpt, count: 500) == excerpt)
    }

    @Test func noLinesWhenTheMatchIsNotInTheExcerpt() {
        #expect(FindPreviewWindow.visibleLines(matchLine: 30, available: 1 ... 13, count: 5) == nil)
    }

    @Test func splitsTheSpareRoomAboveAndBelow() {
        // 188 points inside the insets, 11 lines use 176: 12 spare, 6 above.
        #expect(FindPreviewWindow.topPadding(height: 200, lineHeight: 16, inset: 6) == 12)
        // Exactly full: just the inset.
        #expect(FindPreviewWindow.topPadding(height: 204, lineHeight: 16, inset: 6) == 6)
    }

    @Test func linesFillThePaneToWithinOneLine() {
        for height in stride(from: CGFloat(120), through: 600, by: 7) {
            let count = FindPreviewWindow.lineCount(height: height, lineHeight: 15, inset: 6)
            let top = FindPreviewWindow.topPadding(height: height, lineHeight: 15, inset: 6)
            let bottom = height - top - CGFloat(count) * 15
            #expect(top >= 6 && bottom >= 6, "height \(height)")
            #expect(bottom - top <= 1, "height \(height)") // Centred (rounded down above).
            #expect(top + bottom < 12 + 15, "height \(height)") // Room for one more line would be used.
        }
    }

    @Test func lineHeightIsWholePointsAndHoldsTheFont() {
        let style = FindPreviewTextStyle(fontName: nil, fontSize: 13, tabWidth: 4)
        let font = style.font
        #expect(style.lineHeight == style.lineHeight.rounded())
        #expect(style.lineHeight >= font.ascender - font.descender)
    }
}
