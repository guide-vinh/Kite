import LiveCheckCore
import Testing

struct PixelUniformityTests {
    func image(width: Int, height: Int, pixel: (Int, Int) -> [UInt8]) throws -> RGBAImage {
        var bytes: [UInt8] = []
        for y in 0 ..< height {
            for x in 0 ..< width {
                bytes += pixel(x, y)
            }
        }
        return try #require(RGBAImage(width: width, height: height, bytesPerRow: width * 4, bytes: bytes))
    }

    @Test func emptyImageIsBlank() throws {
        let empty = try #require(RGBAImage(width: 0, height: 0, bytesPerRow: 0, bytes: []))
        #expect(PixelUniformity.verdict(of: empty) == .blank)
    }

    @Test func fullyTransparentIsBlank() throws {
        #expect(try PixelUniformity.verdict(of: image(width: 8, height: 8) { _, _ in [0, 0, 0, 0] }) == .blank)
    }

    @Test func oneColourIsUniformEvenWithNoise() throws {
        let flat = try image(width: 20, height: 20) { x, _ in [200, UInt8(200 + x % 3), 200, 255] }
        #expect(PixelUniformity.verdict(of: flat) == .uniform)
        #expect(PixelUniformity.isBlankOrUniform(flat))
    }

    @Test func aFewOddPixelsStillUniform() throws {
        // 1 of 1000 pixels differs: below the allowed fraction.
        let mostlyFlat = try image(width: 1000, height: 1) { x, _ in x == 500 ? [0, 0, 0, 255] : [255, 255, 255, 255] }
        #expect(PixelUniformity.verdict(of: mostlyFlat) == .uniform)
    }

    @Test func realContentIsDetected() throws {
        let window = try image(width: 40, height: 40) { x, y in
            y < 10 ? [230, 230, 230, 255] : (x < 12 ? [30, 30, 30, 255] : [255, 255, 255, 255])
        }
        #expect(PixelUniformity.verdict(of: window) == .hasContent)
    }

    @Test func stripesHaveContent() throws {
        let stripes = try #require(StripePattern().image())
        #expect(stripes.width == 640)
        #expect(stripes.height == 400)
        #expect(PixelUniformity.verdict(of: stripes) == .hasContent)
    }

    @Test func rgbaImageRejectsShortBuffers() {
        #expect(RGBAImage(width: 2, height: 2, bytesPerRow: 8, bytes: [UInt8](repeating: 0, count: 15)) == nil)
        #expect(RGBAImage(width: 2, height: 1, bytesPerRow: 4, bytes: [UInt8](repeating: 0, count: 8)) == nil)
    }
}

struct StripePatternTests {
    @Test func stripesAlternateEveryFiftyRows() throws {
        let pattern = StripePattern()
        #expect(pattern.colour(row: 0) == pattern.first)
        #expect(pattern.colour(row: 49) == pattern.first)
        #expect(pattern.colour(row: 50) == pattern.second)
        #expect(pattern.colour(row: 399) == pattern.second)
        #expect(pattern.first != pattern.second)
        let image = try #require(pattern.image())
        let offset = image.offset(x: 10, y: 60)
        #expect(Array(image.bytes[offset ..< offset + 4]) == [0xE0, 0xA0, 0x30, 0xFF])
    }
}
