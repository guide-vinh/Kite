import RenderDiffCore
import Testing

struct PixelComparerTests {
    private let base = SyntheticImage(width: 40, height: 30)

    @Test func identicalImagesHaveNoBox() throws {
        let buffer = try #require(base.buffer)
        let comparison = try #require(PixelComparer.compare(buffer, buffer, tolerance: 0))
        #expect(comparison.isIdentical)
        #expect(comparison.box == nil)
    }

    @Test func changedRectangleGivesCountAndBox() throws {
        let box = PixelBox(x: 5, y: 7, width: 10, height: 4)
        let original = try #require(base.buffer)
        let changed = try #require(base.painting(box, rgba: [10, 20, 30, 255]).buffer)
        let comparison = try #require(PixelComparer.compare(original, changed, tolerance: 0))
        #expect(comparison.changedPixels == 40)
        #expect(comparison.box == box)
    }

    @Test func boxSpansSeparateChanges() throws {
        let changed = try #require(
            base.painting(PixelBox(x: 1, y: 2, width: 1, height: 1), rgba: [0, 0, 0, 255])
                .painting(PixelBox(x: 30, y: 20, width: 2, height: 3), rgba: [0, 0, 0, 255]).buffer
        )
        let original = try #require(base.buffer)
        let comparison = try #require(PixelComparer.compare(original, changed, tolerance: 0))
        #expect(comparison.changedPixels == 7)
        #expect(comparison.box == PixelBox(x: 1, y: 2, width: 31, height: 21))
    }

    @Test func toleranceIgnoresSmallChannelChanges() throws {
        let box = PixelBox(x: 0, y: 0, width: 3, height: 3)
        let nearly = try #require(base.painting(box, rgba: [243, 238, 240, 255]).buffer)
        let original = try #require(base.buffer)
        #expect(PixelComparer.compare(original, nearly, tolerance: 3)?.isIdentical == true)
        #expect(PixelComparer.compare(original, nearly, tolerance: 2)?.changedPixels == 9)
    }

    @Test func alphaChangeCounts() throws {
        let box = PixelBox(x: 39, y: 29, width: 1, height: 1)
        let original = try #require(base.buffer)
        let changed = try #require(base.painting(box, rgba: [240, 240, 240, 0]).buffer)
        let comparison = try #require(PixelComparer.compare(original, changed, tolerance: 0))
        #expect(comparison.box == box)
    }

    @Test func differentSizesDoNotCompare() throws {
        let original = try #require(base.buffer)
        let other = try #require(SyntheticImage(width: 41, height: 30).buffer)
        #expect(PixelComparer.compare(original, other, tolerance: 0) == nil)
    }

    @Test func bufferRejectsWrongByteCount() {
        #expect(PixelBuffer(width: 2, height: 2, bytes: [0, 0, 0]) == nil)
        #expect(PixelBuffer(width: 0, height: 2, bytes: []) == nil)
    }
}
