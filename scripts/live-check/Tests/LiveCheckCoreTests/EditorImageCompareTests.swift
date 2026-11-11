import LiveCheckCore
import Testing

struct EditorImageCompareTests {
    static func image(width: Int, height: Int, grey: UInt8, alpha: UInt8 = 255) -> RGBAImage? {
        let pixel: [UInt8] = [grey, grey, grey, alpha]
        let bytes = Array([[UInt8]](repeating: pixel, count: width * height).joined())
        return RGBAImage(width: width, height: height, bytesPerRow: width * 4, bytes: bytes)
    }

    @Test func changedPixelsCountsOnlyClearDifferences() throws {
        let white = try #require(Self.image(width: 4, height: 2, grey: 255))
        let nearlyWhite = try #require(Self.image(width: 4, height: 2, grey: 250))
        #expect(EditorImageCompare.changedPixels(white, nearlyWhite) == 0)
        var bytes = white.bytes
        bytes[0] = 0
        bytes[white.offset(x: 3, y: 1) + 2] = 0
        let dotted = try #require(RGBAImage(width: 4, height: 2, bytesPerRow: 16, bytes: bytes))
        #expect(EditorImageCompare.changedPixels(white, dotted) == 2)
        let other = try #require(Self.image(width: 2, height: 2, grey: 255))
        #expect(EditorImageCompare.changedPixels(white, other) == nil)
    }

    @Test func meanLuminanceOfLightDarkAndTransparent() throws {
        let light = try #require(Self.image(width: 3, height: 3, grey: 240))
        let dark = try #require(Self.image(width: 3, height: 3, grey: 30))
        let lightMean = try #require(EditorImageCompare.meanLuminance(light))
        let darkMean = try #require(EditorImageCompare.meanLuminance(dark))
        #expect(abs(lightMean - 240) < 0.01)
        #expect(lightMean - darkMean > EditorLimits.darkLuminanceGap)
        let clear = try #require(Self.image(width: 2, height: 2, grey: 0, alpha: 0))
        #expect(EditorImageCompare.meanLuminance(clear) == nil)
    }
}
