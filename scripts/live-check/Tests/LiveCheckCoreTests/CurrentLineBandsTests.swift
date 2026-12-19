import CoreGraphics
import LiveCheckCore
import Testing

struct CurrentLineBandsTests {
    private let background: [UInt8] = [30, 32, 40]
    private let band: [UInt8] = [40, 52, 70]

    @Test func onlyTheOddLineIsBanded() {
        let samples = [0: background, 1: background, 2: band, 4: [31, 33, 41], 5: background]
        #expect(CurrentLineBands.banded(samples) == [2])
    }

    @Test func staleBandsAreAllReported() {
        let samples = [0: band, 1: background, 2: band, 3: background, 4: band, 5: background, 6: background]
        #expect(CurrentLineBands.banded(samples) == [0, 2, 4])
    }

    @Test func noSamplesNoBands() {
        #expect(CurrentLineBands.banded([:]).isEmpty)
    }

    @Test func colorReadsThePixelUnderAPointAtTheScreenScale() throws {
        var bytes = [UInt8](repeating: 0, count: 4 * 4 * 4)
        let offset = (3 * 4 + 2) * 4 // Pixel (2, 3).
        bytes[offset ..< offset + 4] = [9, 8, 7, 255]
        let image = try #require(RGBAImage(width: 4, height: 4, bytesPerRow: 16, bytes: bytes))
        let window = CGRect(x: 100, y: 50, width: 2, height: 2) // 2x scale.
        #expect(CurrentLineBands.color(at: CGPoint(x: 101.2, y: 51.6), window: window, in: image) == [9, 8, 7])
        #expect(CurrentLineBands.color(at: CGPoint(x: 99, y: 51), window: window, in: image) == nil)
    }

    @Test func theSamplePointSitsInsideTheVisibleRightEdge() {
        let line = CGRect(x: 10, y: 100, width: 50, height: 16)
        let editor = CGRect(x: 0, y: 0, width: 500, height: 400)
        let wide = CGRect(x: 0, y: 0, width: 900, height: 600)
        #expect(CurrentLineBands.point(line: line, editor: editor, window: wide, inset: 60) == CGPoint(x: 440, y: 108))
        let narrow = CGRect(x: 0, y: 0, width: 300, height: 600) // A text area wider than the window.
        #expect(CurrentLineBands.point(line: line, editor: editor, window: narrow, inset: 60) == CGPoint(
            x: 240,
            y: 108
        ))
    }
}
